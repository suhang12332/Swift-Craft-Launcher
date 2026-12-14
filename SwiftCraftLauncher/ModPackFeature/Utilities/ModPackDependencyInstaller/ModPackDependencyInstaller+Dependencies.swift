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

        // The preceding file batch can finish before FSEvents delivers its last changes.
        let installedHashes: Set<String> = if dependencies.isEmpty {
            []
        } else {
            await DIContainer.shared.core.modScanner.installedHashes(
                in: resourceDir.appendingPathComponent(ResourceType.mod.folderName, isDirectory: true),
                mode: .full,
            )
        }

        let semaphore = AsyncSemaphore(value: downloadSemaphoreValue)
        let completedCount = AtomicCounter()

        let results = await withTaskGroup(of: (Int, ModrinthIndexProjectDependency?).self) { group in
            for (index, dep) in dependencies.enumerated() {
                group.addTask {
                    await semaphore.wait()
                    let outcome = await installOrSkipDependency(
                        dep: dep,
                        gameInfo: gameInfo,
                        installedHashes: installedHashes,
                    )
                    await semaphore.signal()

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
        installedHashes: Set<String>,
    ) async -> DependencyInstallOutcome {
        if dep.projectId == "P7dR8mSH", gameInfo.modLoader.lowercased() == GameLoader.quilt.rawValue {
            return .skipped
        }

        guard let projectId = dep.projectId else {
            AppLog.modPack.error("Dependency missing project ID")
            return .failed
        }

        guard let version = await resolveVersion(
            versionId: dep.versionId,
            projectId: projectId,
            gameInfo: gameInfo,
        ) else { return .failed }
        if ModrinthService.isAnyVersionInstalled([version], in: installedHashes) {
            return .skipped
        }
        do {
            let detail = try await ModrinthService.fetchProjectDetailsThrowing(id: projectId)
            let installed = try await ResourceInstaller.install(
                version: version,
                projectDetail: detail,
                gameInfo: gameInfo,
                resourceType: ResourceType.mod.rawValue,
            )
            guard installed != nil else {
                AppLog.modPack.error("No primary file found: \(version.id)")
                return .failed
            }
            return .installed
        } catch {
            AppLog.modPack.error("Failed to install dependency: \(projectId)")
            return .failed
        }
    }

    private static func resolveVersion(
        versionId: String?,
        projectId: String,
        gameInfo: GameVersionInfo,
    ) async -> ModrinthProjectDetailVersion? {
        let isCurseForge = projectId.asProjectId.isCurseForge
        do {
            if let versionId {
                let version = try await ModrinthService.fetchProjectVersionThrowing(id: versionId)
                guard version.gameVersions.contains(gameInfo.gameVersion),
                      isCurseForge || version.loaders.contains(gameInfo.modLoader) else {
                    AppLog.modPack.error("Version incompatible: \(versionId)")
                    return nil
                }
                return version
            }

            let versions = try await ModrinthService.fetchProjectVersionsFilter(
                id: projectId,
                selectedVersions: [gameInfo.gameVersion],
                selectedLoaders: [gameInfo.modLoader],
                type: ResourceType.mod.rawValue,
            )
            let compatible = versions.lazy.filter { version in
                // CurseForge versions are filtered by the API and expose no loaders.
                version.gameVersions.contains(gameInfo.gameVersion) &&
                    (isCurseForge || version.loaders.contains(gameInfo.modLoader))
            }
            guard let latest = compatible.max(by: { $0.datePublished < $1.datePublished }) else {
                AppLog.modPack.error("No compatible version found: \(projectId)")
                return nil
            }
            return latest
        } catch {
            AppLog.modPack.error("Failed to resolve dependency version: \(versionId ?? projectId)")
            return nil
        }
    }
}
