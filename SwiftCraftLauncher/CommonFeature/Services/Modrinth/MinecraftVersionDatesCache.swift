//
//  MinecraftVersionDatesCache.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Caches Minecraft version release dates in a single JSON file.
///
/// Dates are added on demand when a specific version is queried. Release dates are
/// immutable, so the cache never expires. The file is read on each lookup and not
/// retained in memory, keeping the cache's resident memory close to zero.
final class MinecraftVersionDatesCache: @unchecked Sendable {
    private let lock = NSLock()

    private var fileURL: URL {
        AppPaths.versionCache.appendingPathComponent(AppConstants.FileNames.versionDates)
    }

    /// Returns the cached release date for a version, if available.
    func date(for version: String) -> String? {
        lock.withLock { loadDatesFromDisk()[version] }
    }

    /// Stores a single version's release date if it is not cached yet.
    func update(version: String, date: String) {
        lock.withLock {
            var dates = loadDatesFromDisk()
            guard dates[version] == nil else { return }
            dates[version] = date
            save(dates)
        }
    }

    private func loadDatesFromDisk() -> [String: String] {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([String: String].self, from: data) else {
            return [:]
        }
        return decoded
    }

    private func save(_ dates: [String: String]) {
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true,
            )
            let data = try JSONEncoder().encode(dates)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            AppLog.common.error(
                "Failed to save Minecraft version dates cache: \(error.localizedDescription)",
            )
        }
    }
}
