//
//  ModScanner+DirectoryHash.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Directory hash scanning and FSEvents watcher management for mod directories.
extension ModScanner {
    /// Reads the directory and returns all jar and zip files.
    ///
    /// Uses the same shared directory-listing cache as the overview and local lists.
    func readJarZipFiles(from dir: URL) throws -> [URL] {
        try resourceFileCache.existingArchiveFiles(in: dir)
    }

    /// Rebuilds the hash set for a directory, updating both the general cache and the mod installation cache when applicable.
    /// - Parameter notify: When `true`, posts `.localResourceChanged` after the rebuild if the hash set changed.
    ///   Initial cache population passes `false` so opening a game does not trigger a redundant UI refresh.
    func rebuildDirectoryHashes(
        dir: URL,
        gameNameHint: String? = nil,
        notify: Bool = true,
    ) async throws -> Set<String> {
        let standardizedDir = dir.standardizedFileURL
        let previousHashes = await DIContainer.shared.core.directoryHashCache.get(for: standardizedDir)
        let jarFiles = try readJarZipFiles(from: standardizedDir)

        let concurrentCount = DIContainer.shared.ui.gameSettingsManager.concurrentDownloads
        let semaphore = AsyncSemaphore(value: concurrentCount)

        let hashes: Set<String> = await withTaskGroup(of: String?.self) { group in
            for fileURL in jarFiles {
                group.addTask {
                    await semaphore.wait()
                    defer { Task { await semaphore.signal() } }

                    guard let hash = await self.sha1Hash(of: fileURL) else {
                        return nil
                    }
                    return hash
                }
            }

            var result: Set<String> = []
            for await hash in group {
                if let hash {
                    result.insert(hash)
                }
            }
            return result
        }

        await DIContainer.shared.core.directoryHashCache.set(hashes, for: standardizedDir)

        let resolvedGameName = gameNameHint ?? extractGameName(from: standardizedDir)

        if isModsDirectory(standardizedDir) {
            await DIContainer.shared.core.modInstallationCache.setAllModsInstalled(
                for: resolvedGameName,
                hashes: hashes,
            )
        }

        // A pure rename keeps file contents intact, so the hash set is unchanged and the resource set
        // did not really change. Toggling `.disable` is exactly that; announcing it only re-scans the UI.
        if notify, previousHashes != hashes {
            await MainActor.run {
                NotificationCenter.default.post(
                    name: .localResourceChanged,
                    object: nil,
                    userInfo: ["gameName": resolvedGameName],
                )
            }
        }

        return hashes
    }

    /// Ensures the FSEvents watcher is registered for the given directory.
    func ensureFSEventsWatcherRegistered(
        standardizedDirectory: URL,
        gameNameHint: String?,
    ) async {
        let hint: String? = {
            if let gameNameHint {
                return gameNameHint
            }
            guard isModsDirectory(standardizedDirectory) else { return nil }
            return extractGameName(from: standardizedDirectory)
        }()
        await DIContainer.shared.core.modDirectoryWatcherRegistry.ensureWatching(
            directoryURL: standardizedDirectory,
            gameNameHint: hint,
        )
    }

    /// Restricts directory watchers to the selected game.
    /// - Parameter game: The currently selected game, or `nil` when no game is selected.
    func updateWatchedGame(_ game: GameVersionInfo?) async {
        let gameDirectory = game.map { AppPaths.profileDirectory(gameName: $0.gameName) }
        await DIContainer.shared.core.modDirectoryWatcherRegistry.setActiveGameDirectory(gameDirectory)

        guard let game else { return }

        for resourceType in ResourceType.allCases {
            guard let directory = AppPaths.resourceDirectory(for: resourceType.rawValue, gameName: game.gameName) else { continue }
            await ensureFSEventsWatcherRegistered(
                standardizedDirectory: directory.standardizedFileURL,
                gameNameHint: game.gameName,
            )
        }
    }

    /// Returns cached detail IDs or performs a full scan if no cache exists.
    func scanAllDetailIdsAfterWatcherRegisteredThrowing(
        standardizedDirectory: URL,
    ) async throws -> Set<String> {
        if let cached = await DIContainer.shared.core.directoryHashCache.get(for: standardizedDirectory) {
            return cached
        }
        return try await rebuildDirectoryHashes(dir: standardizedDirectory, notify: false)
    }

    /// Scans the directory for all detail IDs, returning a set for O(1) lookups.
    public func scanAllDetailIdsThrowing(in dir: URL) async throws -> Set<String> {
        let standardizedDir = dir.standardizedFileURL
        await ensureFSEventsWatcherRegistered(
            standardizedDirectory: standardizedDir,
            gameNameHint: nil,
        )
        return try await scanAllDetailIdsAfterWatcherRegisteredThrowing(
            standardizedDirectory: standardizedDir,
        )
    }

    /// Scans the mods directory for the given game in the background.
    public func scanGameModsDirectory(game: GameVersionInfo) async {
        let modsDir = AppPaths.modsDirectory(gameName: game.gameName)

        guard FileManager.default.fileExists(atPath: modsDir.path) else {
            AppLog.game.debug("Game \(game.gameName) mods directory does not exist, skipping scan")
            return
        }

        let standardizedModsDir = modsDir.standardizedFileURL
        await ensureFSEventsWatcherRegistered(
            standardizedDirectory: standardizedModsDir,
            gameNameHint: game.gameName,
        )

        do {
            let detailIds = try await scanAllDetailIdsAfterWatcherRegisteredThrowing(
                standardizedDirectory: standardizedModsDir,
            )
            AppLog.game.debug("Game \(game.gameName) scan completed, found \(detailIds.count) mods")
        } catch {
            let globalError = GlobalError.from(error)
            AppLog.game.error("Failed to scan game \(game.gameName) mods directory: \(globalError.localizedDescription)")
        }
    }

    /// Returns `true` if the directory is a mods directory.
    func isModsDirectory(_ dir: URL) -> Bool {
        dir.lastPathComponent.lowercased() == "mods"
    }

    /// Extracts the game name from a game resource directory path.
    func extractGameName(from modsDir: URL) -> String {
        modsDir.deletingLastPathComponent().lastPathComponent
    }
}
