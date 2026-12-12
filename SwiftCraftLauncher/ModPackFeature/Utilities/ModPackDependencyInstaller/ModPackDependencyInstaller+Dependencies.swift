//
//  ModPackDependencyInstaller+Dependencies.swift
//  ModPackFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

extension ModPackDependencyInstaller {
    /// Installs all required dependencies for the modpack.
    /// - Returns: The dependencies that failed to install (empty when all succeeded).
    static func installModPackDependencies(
        dependencies: [ModrinthIndexProjectDependency],
        gameInfo: GameVersionInfo,
        resourceDir: URL,
        onProgressUpdate: (@Sendable (String, Int, Int, DownloadType) -> Void)?,
    ) async -> [ModrinthIndexProjectDependency] {
        onProgressUpdate?(
            "modpack.progress.dependencies_installation_started".localized(),
            0,
            dependencies.count,
            .dependencies,
        )

        let semaphore = AsyncSemaphore(value: downloadSemaphoreValue)
        let completedCount = AtomicCounter()

        let results = await withTaskGroup(of: (Int, ModrinthIndexProjectDependency?).self) { group in
            for (index, dep) in dependencies.enumerated() {
                group.addTask {
                    await semaphore.wait()
                    defer { Task { await semaphore.signal() } }

                    let outcome = await installOrSkipDependency(
                        dep: dep,
                        gameInfo: gameInfo,
                        resourceDir: resourceDir,
                    )

                    switch outcome {
                    case .skipped:
                        let currentCount = await completedCount.increment()
                        onProgressUpdate?(
                            "modpack.progress.dependency_skipped".localized(),
                            currentCount,
                            dependencies.count,
                            .dependencies,
                        )
                        return (index, nil)
                    case .installed:
                        let currentCount = await completedCount.increment()
                        let dependencyName = dep.projectId ?? "Unknown dependency"
                        onProgressUpdate?(dependencyName, currentCount, dependencies.count, .dependencies)
                        return (index, nil)
                    case .failed:
                        return (index, dep)
                    }
                }
            }

            var results: [(Int, ModrinthIndexProjectDependency?)] = []
            for await result in group {
                results.append(result)
            }
            return results.sorted { $0.0 < $1.0 }
        }

        let failedDependencies = results.compactMap(\.1)

        if !failedDependencies.isEmpty {
            AppLog.modPack.error("\(failedDependencies.count) dependencies failed to install")
            return failedDependencies
        }

        onProgressUpdate?(
            "modpack.progress.dependencies_installation_completed".localized(),
            dependencies.count,
            dependencies.count,
            .dependencies,
        )

        return []
    }

    private enum DependencyInstallOutcome {
        case skipped
        case installed
        case failed
    }

    /// Resolves a dependency, checks whether the selected version is already
    /// installed, and installs it when needed. The version list is fetched only once.
    private static func installOrSkipDependency(
        dep: ModrinthIndexProjectDependency,
        gameInfo: GameVersionInfo,
        resourceDir: URL,
    ) async -> DependencyInstallOutcome {
        if dep.projectId == "P7dR8mSH", gameInfo.modLoader.lowercased() == GameLoader.quilt.rawValue {
            return .skipped
        }

        guard let projectId = dep.projectId else {
            AppLog.modPack.error("Dependency missing project ID")
            return .failed
        }

        if let versionId = dep.versionId {
            return await installOrSkipVersion(
                versionId: versionId,
                projectId: projectId,
                gameInfo: gameInfo,
                resourceDir: resourceDir,
            )
        }
        return await installOrSkipLatestVersion(
            projectId: projectId,
            gameInfo: gameInfo,
            resourceDir: resourceDir,
        )
    }

    private static func installOrSkipVersion(
        versionId: String,
        projectId: String,
        gameInfo: GameVersionInfo,
        resourceDir: URL,
    ) async -> DependencyInstallOutcome {
        guard let version = try? await ModrinthService.fetchProjectVersionThrowing(id: versionId) else {
            AppLog.modPack.error("Failed to get version details: \(versionId)")
            return .failed
        }

        guard version.gameVersions.contains(gameInfo.gameVersion),
              version.loaders.contains(gameInfo.modLoader) else {
            AppLog.modPack.error("Version incompatible: \(versionId)")
            return .failed
        }

        if let primaryFile = ModrinthService.filterPrimaryFiles(from: version.files),
           await DIContainer.shared.core.modScanner.isModInstalled(
               hash: primaryFile.hashes.sha1,
               in: AppPaths.modsDirectory(gameName: gameInfo.gameName),
           ) {
            return .skipped
        }

        return await installResolvedVersion(
            version: version,
            projectId: projectId,
            gameInfo: gameInfo,
            resourceDir: resourceDir,
        ) ? .installed : .failed
    }

    private static func installOrSkipLatestVersion(
        projectId: String,
        gameInfo: GameVersionInfo,
        resourceDir: URL,
    ) async -> DependencyInstallOutcome {
        do {
            let versions = try await ModrinthService.fetchProjectVersionsFilter(
                id: projectId,
                selectedVersions: [gameInfo.gameVersion],
                selectedLoaders: [gameInfo.modLoader],
                type: ResourceType.mod.rawValue,
            )
            let sortedVersions = versions.sorted { $0.datePublished > $1.datePublished }

            guard let latestVersion = sortedVersions.first(where: { version in
                version.gameVersions.contains(gameInfo.gameVersion) &&
                    version.loaders.contains(gameInfo.modLoader)
            }) else {
                AppLog.modPack.error("No compatible version found: \(projectId)")
                return .failed
            }

            if let primaryFile = ModrinthService.filterPrimaryFiles(from: latestVersion.files),
               await DIContainer.shared.core.modScanner.isModInstalled(
                   hash: primaryFile.hashes.sha1,
                   in: AppPaths.modsDirectory(gameName: gameInfo.gameName),
               ) {
                return .skipped
            }

            return await installResolvedVersion(
                version: latestVersion,
                projectId: projectId,
                gameInfo: gameInfo,
                resourceDir: resourceDir,
            ) ? .installed : .failed
        } catch {
            AppLog.modPack.error("Failed to get project versions: \(projectId)")
            return .failed
        }
    }

    private static func installResolvedVersion(
        version: ModrinthProjectDetailVersion,
        projectId: String,
        gameInfo: GameVersionInfo,
        resourceDir: URL,
    ) async -> Bool {
        do {
            let projectDetail = try await ModrinthService.fetchProjectDetailsThrowing(id: projectId)
            return await downloadAndInstallVersion(
                version: version,
                projectDetail: projectDetail,
                gameInfo: gameInfo,
                resourceDir: resourceDir,
            )
        } catch {
            AppLog.modPack.error("Failed to get project details: \(projectId)")
            return false
        }
    }

    private static func downloadAndInstallVersion(
        version: ModrinthProjectDetailVersion,
        projectDetail: ModrinthProjectDetail,
        gameInfo: GameVersionInfo,
        resourceDir _: URL,
    ) async -> Bool {
        do {
            let installed = try await ResourceInstaller.install(
                version: version,
                projectDetail: projectDetail,
                gameInfo: gameInfo,
                resourceType: ResourceType.mod.rawValue,
            )
            guard installed != nil else {
                AppLog.modPack.error("No primary file found: \(version.id)")
                return false
            }
            return true
        } catch {
            AppLog.modPack.error("Failed to download dependency")
            return false
        }
    }
}
