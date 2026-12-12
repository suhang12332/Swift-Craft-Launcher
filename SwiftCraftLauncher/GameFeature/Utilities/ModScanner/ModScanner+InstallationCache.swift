//
//  ModScanner+InstallationCache.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Directory-scoped hash cache shared by every resource type.
extension ModScanner {
    /// Caches the set of file hashes for each directory, keyed by the absolute directory path.
    actor DirectoryHashCache {
        private var cache: [String: Set<String>] = [:]

        init() { }

        func get(for directory: URL) -> Set<String>? {
            cache[Self.key(for: directory)]
        }

        @discardableResult
        func set(_ hashes: Set<String>, for directory: URL) -> Bool {
            let key = Self.key(for: directory)
            let previousHashes = cache.updateValue(hashes, forKey: key)
            return previousHashes != hashes
        }

        /// Inserts a hash into an existing directory entry.
        ///
        /// Does nothing when the directory has not been scanned yet: starting from a
        /// single hash would make every other file look uninstalled. The next scan
        /// reads the complete directory from disk instead.
        @discardableResult
        func insert(_ hash: String, for directory: URL) -> Bool {
            let key = Self.key(for: directory)
            guard var hashes = cache[key] else { return false }
            let inserted = hashes.insert(hash).inserted
            cache[key] = hashes
            return inserted
        }

        /// Removes a hash from an existing directory entry.
        @discardableResult
        func remove(_ hash: String, for directory: URL) -> Bool {
            let key = Self.key(for: directory)
            guard var hashes = cache[key] else { return false }
            let removed = hashes.remove(hash) != nil
            cache[key] = hashes
            return removed
        }

        /// Removes cached entries for the given directory and all of its subdirectories.
        func removeEntries(under directory: URL) {
            let target = Self.key(for: directory)
            let prefix = target + "/"
            cache = cache.filter { entry in
                entry.key != target && !entry.key.hasPrefix(prefix)
            }
        }

        private static func key(for directory: URL) -> String {
            directory.standardizedFileURL.path
        }
    }

    /// Records a newly installed resource in its directory's hash set.
    func addResourceHash(_ hash: String, in directory: URL) async {
        if await DIContainer.shared.core.directoryHashCache.insert(hash, for: directory) {
            resourceFileCache.invalidate(directory)
            await notifyLocalResourceChanged(gameName: extractGameName(from: directory))
        }
    }

    /// Removes a deleted resource from its directory's hash set.
    func removeResourceHash(_ hash: String, in directory: URL) async {
        if await DIContainer.shared.core.directoryHashCache.remove(hash, for: directory) {
            resourceFileCache.invalidate(directory)
            await notifyLocalResourceChanged(gameName: extractGameName(from: directory))
        }
    }

    /// Drops every cached directory under the game's profile, including its resource folders.
    func clearResourceHashCache(for gameName: String) async {
        await DIContainer.shared.core.directoryHashCache.removeEntries(
            under: AppPaths.profileDirectory(gameName: gameName),
        )
    }
}
