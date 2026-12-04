//
//  ModDirectoryWatcherRegistry.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Manages a registry of directory watchers for mod directories.
actor ModDirectoryWatcherRegistry {
    private var watchers: [String: ModsDirectoryTreeWatcher] = [:]
    private var activeGameDirectoryPath: String?

    /// Drops watchers that do not belong to the selected game.
    func setActiveGameDirectory(_ directoryURL: URL?) {
        let path = directoryURL?.standardizedFileURL.path
        guard path != activeGameDirectoryPath else { return }

        activeGameDirectoryPath = path

        if let path {
            watchers = watchers.filter { $0.key.hasPrefix(path + "/") }
        } else {
            watchers.removeAll()
        }
    }

    /// Ensures a directory is being watched for mod changes.
    /// - Parameters:
    ///   - directoryURL: The directory URL to watch.
    ///   - gameNameHint: An optional game name hint for scheduling directory hash rebuilds.
    func ensureWatching(directoryURL: URL, gameNameHint: String?) {
        let standardized = directoryURL.standardizedFileURL
        let key = standardized.path
        guard let activeGameDirectoryPath,
              key.hasPrefix(activeGameDirectoryPath + "/") else {
            return
        }
        if watchers[key] != nil {
            return
        }
        guard FileManager.default.fileExists(atPath: key) else {
            return
        }

        let hint = gameNameHint
        let watcher = ModsDirectoryTreeWatcher(path: key) {
            DIContainer.shared.core.modScanner.scheduleDirectoryHashRebuild(
                standardizedDirectoryURL: standardized,
                gameNameHint: hint,
            )
        }
        watchers[key] = watcher
    }
}
