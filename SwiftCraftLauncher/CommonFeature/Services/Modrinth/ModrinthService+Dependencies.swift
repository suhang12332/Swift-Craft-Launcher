//
//  ModrinthService+Dependencies.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Provides dependency resolution for Modrinth projects.
extension ModrinthService {
    static func fetchProjectDependencies(
        type: String,
        installedHashes: @escaping @Sendable () async -> Set<String>,
        version: ModrinthProjectDetailVersion,
        selectedVersions: [String],
        selectedLoaders: [String],
    ) async throws -> ModrinthProjectDependency {
        let projectId = version.projectId.asProjectId

        if projectId.isCurseForge {
            return try await CurseForgeService.fetchProjectDependenciesAsModrinth(
                type: type,
                installedHashes: installedHashes,
                version: version,
                selectedVersions: selectedVersions,
                selectedLoaders: selectedLoaders,
            )
        }

        let context = DependencyResolver.Context(
            installedHashes: installedHashes,
            version: version,
            fetchVersions: { projectID in
                try await fetchProjectVersionsFilter(
                    id: projectID,
                    selectedVersions: selectedVersions,
                    selectedLoaders: selectedLoaders,
                    type: type,
                )
            },
            fetchVersionById: { versionID in
                try await fetchProjectVersionThrowing(id: versionID)
            },
        )
        return try await DependencyResolver.resolveThrowing(context)
    }

    static func checkProjectInstallation(
        projectId: String,
        selectedVersions: [String],
        selectedLoaders: [String],
        type: String,
        modsDir: URL,
    ) async -> (isInstalled: Bool, hashes: Set<String>?) {
        do {
            let versions = try await fetchProjectVersionsFilter(
                id: projectId,
                selectedVersions: selectedVersions,
                selectedLoaders: selectedLoaders,
                type: type,
            )
            guard !versions.isEmpty else { return (false, nil) }
            let hashes = await DIContainer.shared.core.modScanner.installedHashes(in: modsDir)
            return (isAnyVersionInstalled(versions, in: hashes), hashes)
        } catch {
            let globalError = GlobalError.from(error)
            AppLog.common.error("Failed to check project installation status (ID: \(projectId)): \(globalError.localizedDescription)")
            DIContainer.shared.core.errorHandler.handle(globalError)
        }

        return (false, nil)
    }

    /// Match all candidate versions against one directory snapshot.
    static func isAnyVersionInstalled(
        _ versions: [ModrinthProjectDetailVersion],
        in hashes: Set<String>,
    ) -> Bool {
        guard !hashes.isEmpty else { return false }
        return versions.contains { version in
            guard let file = filterPrimaryFiles(from: version.files) else { return false }
            return hashes.contains(file.hashes.sha1)
        }
    }
}
