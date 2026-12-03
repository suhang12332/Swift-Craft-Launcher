//
//  AppCacheManager.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Provides thread-safe JSON-based caching organized by namespaces.
///
/// `@unchecked Sendable`: all cache file access is serialized by `lock`.
class AppCacheManager: @unchecked Sendable {
    private let lock = NSLock()

    init() { }

    /// Removes the entire application cache directory.
    func clearAll() {
        lock.withLock {
            let cacheURL = AppPaths.appCache
            let fileManager = FileManager.default
            guard fileManager.fileExists(atPath: cacheURL.path) else { return }

            do {
                try fileManager.removeItem(at: cacheURL)
            } catch {
                AppLog.common.error(
                    "Failed to clear app cache at \(cacheURL.path): \(error.localizedDescription)",
                )
            }
        }
    }

    private func fileURL(for namespace: String, in directory: URL = AppPaths.appCache) throws -> URL {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch {
            throw GlobalError.fileSystem(
                i18nKey: "error.filesystem.cache_directory_creation_failed",
                level: .notification,
                message: "Failed to create cache directory at \(directory.path): \(error.localizedDescription)",
            )
        }

        return directory.appendingPathComponent("\(namespace).json")
    }

    /// Stores a codable value in the specified namespace.
    /// - Parameters:
    ///   - namespace: The cache namespace.
    ///   - key: The cache key.
    ///   - value: The value to store.
    /// - Throws: A `GlobalError` when encoding or persistence fails.
    func set(namespace: String, key: String, value: some Codable, directory: URL = AppPaths.appCache) throws {
        try lock.withLock {
            var nsDict = try loadNamespace(namespace, directory: directory)

            do {
                let data = try JSONEncoder().encode(value)
                nsDict[key] = data
                try saveNamespace(namespace, dict: nsDict, directory: directory)
            } catch {
                throw GlobalError.validation(
                    i18nKey: "error.validation.cache_data_encode_failed",
                    level: .notification,
                    message: "Failed to encode cache data for namespace \(namespace), key \(key): \(error.localizedDescription)",
                )
            }
        }
    }

    /// Stores several codable values in one namespace with a single read and write of its file.
    ///
    /// Prefer this over calling `set` in a loop: each `set` call reloads and rewrites the whole namespace file.
    /// - Parameters:
    ///   - namespace: The cache namespace.
    ///   - entries: The key/value pairs to store. Existing keys are overwritten.
    ///   - directory: The cache directory.
    /// - Throws: A `GlobalError` when encoding or persistence fails.
    func setBatch(
        namespace: String,
        entries: [String: some Codable],
        directory: URL = AppPaths.appCache,
    ) throws {
        guard !entries.isEmpty else { return }
        try lock.withLock {
            var nsDict = try loadNamespace(namespace, directory: directory)

            do {
                let encoder = JSONEncoder()
                for (key, value) in entries {
                    nsDict[key] = try encoder.encode(value)
                }
            } catch {
                throw GlobalError.validation(
                    i18nKey: "error.validation.cache_data_encode_failed",
                    level: .notification,
                    message: "Failed to encode cache data for namespace \(namespace): \(error.localizedDescription)",
                )
            }
            try saveNamespace(namespace, dict: nsDict, directory: directory)
        }
    }

    /// Retrieves a cached value for the given key and namespace.
    /// - Parameters:
    ///   - namespace: The cache namespace.
    ///   - key: The cache key.
    ///   - type: The expected value type.
    /// - Returns: The decoded value, or `nil` if not found or decoding fails.
    func get<T: Codable>(namespace: String, key: String, as _: T.Type, directory: URL = AppPaths.appCache) -> T? {
        lock.withLock {
            do {
                let nsDict = try loadNamespace(namespace, directory: directory)
                guard let data = nsDict[key] else { return nil }

                do {
                    return try JSONDecoder().decode(T.self, from: data)
                } catch {
                    DIContainer.shared.core.errorHandler.handle(GlobalError.validation(
                        i18nKey: "error.validation.cache_data_decode_failed",
                        level: .silent,
                        message: "Failed to decode cache data for namespace \(namespace), key \(key): \(error.localizedDescription)",
                    ))
                    return nil
                }
            } catch {
                DIContainer.shared.core.errorHandler.handle(error)
                return nil
            }
        }
    }

    private func loadNamespace(_ namespace: String, directory: URL = AppPaths.appCache) throws -> [String: Data] {
        let url = try fileURL(for: namespace, in: directory)

        guard FileManager.default.fileExists(atPath: url.path) else {
            return [:]
        }

        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode([String: Data].self, from: data)
        } catch {
            throw GlobalError.fileSystem(
                i18nKey: "error.filesystem.cache_read_failed",
                level: .notification,
                message: "Failed to read cache file for namespace \(namespace) from \(url.path): \(error.localizedDescription)",
            )
        }
    }

    private func saveNamespace(_ namespace: String, dict: [String: Data], directory: URL = AppPaths.appCache) throws {
        let url = try fileURL(for: namespace, in: directory)

        do {
            let data = try JSONEncoder().encode(dict)
            try data.write(to: url)
        } catch {
            throw GlobalError.fileSystem(
                i18nKey: "error.filesystem.cache_write_failed",
                level: .notification,
                message: "Failed to write cache file for namespace \(namespace) to \(url.path): \(error.localizedDescription)",
            )
        }
    }
}
