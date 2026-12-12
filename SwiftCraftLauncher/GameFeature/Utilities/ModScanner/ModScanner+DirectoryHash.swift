//
//  ModScanner+DirectoryHash.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Darwin
import Foundation

/// Directory hash scanning for local resources.
extension ModScanner.DirectoryHashCache {
    private static let hashConcurrency = 4
    private static let hashSlots = AsyncSemaphore(value: hashConcurrency)

    /// A missing directory has no cache entry; an empty directory has an empty set.
    nonisolated func scanHashes(in directory: URL) async throws -> Set<String>? {
        guard let files = try await ModScanner.archiveFiles(in: directory) else { return nil }
        return await withTaskGroup(of: String?.self) { group in
            var hashes = Set<String>(minimumCapacity: files.count)
            for (index, file) in files.enumerated() {
                guard !Task.isCancelled else { break }
                if index >= Self.hashConcurrency, let result = await group.next(), let hash = result {
                    hashes.insert(hash)
                }
                group.addTask(priority: .utility) {
                    await Self.hashSlots.wait()
                    let hash = Task.isCancelled ? nil : try? SHA1Calculator.sha1(ofFileAt: file)
                    await Self.hashSlots.signal()
                    return hash
                }
            }
            for await case let hash? in group {
                hashes.insert(hash)
            }
            return hashes
        }
    }

    @MainActor
    static func notifyLocalResourceChanged(in directory: URL) {
        guard !Task.isCancelled else { return }
        NotificationCenter.default.post(
            name: .localResourceChanged,
            object: nil,
            userInfo: [
                "gameName": ModScanner.extractGameName(from: directory),
                "folder": directory.lastPathComponent,
            ],
        )
    }
}

extension ModScanner {
    static func existingDirectoryKey(for directory: URL) -> String? {
        guard let resolved = realpath(directory.path, nil) else { return nil }
        defer { free(resolved) }
        return String(cString: resolved)
    }

    /// Resolve the existing parent so deleted paths keep their canonical key (including `/var` aliases).
    static func directoryKey(for directory: URL) -> String {
        if let key = existingDirectoryKey(for: directory) {
            return key
        }
        let parent = directory.deletingLastPathComponent()
        guard parent.path != directory.path, !directory.lastPathComponent.isEmpty else { return directory.path }
        return (directoryKey(for: parent) as NSString).appendingPathComponent(directory.lastPathComponent)
    }

    /// Extracts the game name from a game resource directory path.
    static func extractGameName(from modsDir: URL) -> String {
        modsDir.deletingLastPathComponent().lastPathComponent
    }
}
