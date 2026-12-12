//
//  CurseForgeService+Dependencies.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Provides dependency resolution for CurseForge projects.
extension CurseForgeService {
    /// Fetches project dependencies mapped to Modrinth format.
    static func fetchProjectDependenciesAsModrinth(
        type: String,
        installedHashes: @escaping @Sendable () async -> Set<String>,
        version: ModrinthProjectDetailVersion,
        selectedVersions: [String],
        selectedLoaders: [String],
    ) async throws -> ModrinthProjectDependency {
        let context = DependencyResolver.Context(
            installedHashes: installedHashes,
            version: version,
            fetchVersions: { projectID in
                try await ModrinthService.fetchProjectVersionsFilter(
                    id: projectID,
                    selectedVersions: selectedVersions,
                    selectedLoaders: selectedLoaders,
                    type: type,
                )
            },
            // CurseForge dependencies carry no fileId (API limitation), so version-level
            // lookup is not needed; resolution falls back to the first compatible version.
            fetchVersionById: nil,
        )
        return try await DependencyResolver.resolveThrowing(context)
    }
}
