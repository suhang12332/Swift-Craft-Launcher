//
//  OfflineUserServerMap.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Maps offline player IDs to their Yggdrasil authentication profiles.
enum OfflineUserServerMap {
    private static let cache = Cache()
    private static let store = Store(cache: cache)

    private final class Cache: @unchecked Sendable {
        private let lock = NSLock()
        private var map: [String: YggdrasilProfile] = [:]

        func replace(with map: [String: YggdrasilProfile]) {
            lock.withLock { self.map = map }
        }

        func serverKey(for userId: String) -> YggdrasilProfile? {
            lock.withLock { map[userId] }
        }

        func contains(userId: String) -> Bool {
            lock.withLock { map[userId] != nil }
        }
    }

    private actor Store {
        let cache: Cache
        private var map: [String: YggdrasilProfile]?

        init(cache: Cache) {
            self.cache = cache
        }

        func loadIfNeeded() {
            _ = load()
        }

        func setServer(_ profile: YggdrasilProfile) {
            var map = load()
            map[profile.id] = profile
            if save(map) {
                AppLog.common.info("Updated Yggdrasil profile for user \(profile.id), server: \(profile.serverBaseURL)")
            } else {
                AppLog.common.error("Failed to encode Yggdrasil profile for user \(profile.id)")
            }
        }

        func removeServer(for userId: String) {
            var map = load()
            map.removeValue(forKey: userId)
            _ = save(map)
        }

        private func load() -> [String: YggdrasilProfile] {
            if let map {
                return map
            }
            let loaded = Self.loadFromDefaults()
            map = loaded
            cache.replace(with: loaded)
            return loaded
        }

        private func save(_ map: [String: YggdrasilProfile]) -> Bool {
            guard let data = try? JSONEncoder().encode(map) else { return false }
            UserDefaults.standard.set(data, forKey: AppConstants.UserDefaultsKeys.offlineUserServerMap)
            self.map = map
            cache.replace(with: map)
            return true
        }

        private static func loadFromDefaults() -> [String: YggdrasilProfile] {
            guard let data = UserDefaults.standard.data(forKey: AppConstants.UserDefaultsKeys.offlineUserServerMap),
                  let map = try? JSONDecoder().decode([String: YggdrasilProfile].self, from: data) else {
                return [:]
            }
            return map
        }
    }

    /// Loads the mapping from disk once and publishes it to the in-memory cache.
    static func loadIfNeeded() async {
        await store.loadIfNeeded()
    }

    /// Associates a Yggdrasil profile with the specified user.
    static func setServer(_ profile: YggdrasilProfile) async {
        await store.setServer(profile)
    }

    /// Removes the Yggdrasil profile for the specified user.
    /// - Parameter userId: The player identifier.
    static func removeServer(for userId: String) async {
        await store.removeServer(for: userId)
    }

    /// Returns the Yggdrasil profile for the specified user.
    /// - Parameter userId: The player identifier.
    /// - Returns: The associated profile, or `nil` if none exists.
    static func serverKey(for userId: String) -> YggdrasilProfile? {
        cache.serverKey(for: userId)
    }

    /// Indicates whether the specified user has an associated Yggdrasil profile.
    static func contains(userId: String) -> Bool {
        cache.contains(userId: userId)
    }
}
