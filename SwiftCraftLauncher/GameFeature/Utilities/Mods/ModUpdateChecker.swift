//
//  ModUpdateChecker.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Checks whether locally installed mods have updates available on Modrinth.
enum ModUpdateChecker {
    /// The result of an update check.
    enum UpdateCheckResult {
        /// A newer version is available.
        case updateAvailable
        /// The installed file matches the latest version.
        case upToDate
        /// The update check could not be completed.
        case failed
    }

    /// Checks whether a locally installed mod has an update available.
    /// - Parameters:
    ///   - projectId: The Modrinth project identifier.
    ///   - gameInfo: The game version and loader information.
    ///   - resourceType: The resource type (mod, datapack, shader, resourcepack).
    ///   - installedFileName: The file name of the currently installed resource, maintained by the caller.
    /// - Returns: The update check result.
    static func checkForUpdate(
        projectId: String,
        gameInfo: GameVersionInfo,
        resourceType: String,
        installedFileName: String? = nil,
    ) async -> UpdateCheckResult {
        guard let installedFileName,
              let resourceDir = AppPaths.resourceDirectory(for: resourceType, gameName: gameInfo.gameName),
              let currentHash = try? await SHA1Calculator.sha1InBackground(
                  ofFileAt: resourceDir.appendingPathComponent(installedFileName),
              ) else {
            return .upToDate
        }

        let loaderFilters = [gameInfo.modLoader.lowercased()]
        let versionFilters = [gameInfo.gameVersion]

        do {
            let versions = try await ModrinthService.fetchProjectVersionsFilter(
                id: projectId,
                selectedVersions: versionFilters,
                selectedLoaders: loaderFilters,
                type: resourceType,
            )

            guard let latestVersion = versions.first,
                  let primaryFile = ModrinthService.filterPrimaryFiles(
                      from: latestVersion.files,
                  ) else {
                return .upToDate
            }

            let latestHash = primaryFile.hashes.sha1

            return currentHash != latestHash ? .updateAvailable : .upToDate
        } catch {
            AppLog.game.error("Failed to check mod updates: \(error.localizedDescription)")
            return .failed
        }
    }
}
