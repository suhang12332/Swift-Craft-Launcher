//
//  ModScanner+DirectoryHash.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Directory hash scanning for local resources.
extension ModScanner {
    /// Reads the directory and returns all jar and zip files.
    ///
    /// Uses the same shared directory-listing cache as the overview and local lists.
    func readJarZipFiles(from dir: URL) throws -> [URL] {
        try resourceFileCache.existingArchiveFiles(in: dir)
    }

    /// Rebuilds the cached hash set for a resource directory.
    /// - Parameter notify: When `true`, posts `.localResourceChanged` after the rebuild if the hash set changed.
    ///   Initial cache population passes `false` so opening a game does not trigger a redundant UI refresh.
    func rebuildDirectoryHashes(
        dir: URL,
        gameNameHint: String? = nil,
        notify: Bool = true,
    ) async throws -> Set<String> {
        let standardizedDir = dir.standardizedFileURL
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

        let changed = await DIContainer.shared.core.directoryHashCache.set(hashes, for: standardizedDir)

        // A pure rename keeps file contents intact, so the hash set is unchanged and the resource set
        // did not really change. Toggling `.disable` is exactly that; announcing it only re-scans the UI.
        if notify, changed {
            await notifyLocalResourceChanged(gameName: gameNameHint ?? extractGameName(from: standardizedDir))
        }

        return hashes
    }

    @MainActor
    func notifyLocalResourceChanged(gameName: String) {
        NotificationCenter.default.post(
            name: .localResourceChanged,
            object: nil,
            userInfo: ["gameName": gameName],
        )
    }

    /// Returns cached file hashes, or scans the directory on a cache miss.
    public func scanAllDetailIdsThrowing(in dir: URL) async throws -> Set<String> {
        let standardizedDir = dir.standardizedFileURL
        if let cached = await DIContainer.shared.core.directoryHashCache.get(for: standardizedDir) {
            return cached
        }
        return try await rebuildDirectoryHashes(dir: standardizedDir, notify: false)
    }

    /// Scans the mods directory for the given game in the background.
    public func scanGameModsDirectory(game: GameVersionInfo) async {
        let modsDir = AppPaths.modsDirectory(gameName: game.gameName)

        guard FileManager.default.fileExists(atPath: modsDir.path) else {
            AppLog.game.debug("Game \(game.gameName) mods directory does not exist, skipping scan")
            return
        }

        do {
            let hashes = try await scanAllDetailIdsThrowing(in: modsDir)
            AppLog.game.debug("Game \(game.gameName) scan completed, found \(hashes.count) mods")
        } catch {
            let globalError = GlobalError.from(error)
            AppLog.game.error("Failed to scan game \(game.gameName) mods directory: \(globalError.localizedDescription)")
        }
    }

    /// Extracts the game name from a game resource directory path.
    func extractGameName(from modsDir: URL) -> String {
        modsDir.deletingLastPathComponent().lastPathComponent
    }
}
