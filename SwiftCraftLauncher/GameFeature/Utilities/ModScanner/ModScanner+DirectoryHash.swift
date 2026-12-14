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

    /// A file's hash together with the metadata that decides whether the hash is still valid.
    struct FileEntry: Equatable, Sendable {
        let hash: String
        let fingerprint: UInt64
    }

    /// One directory's hashes plus the per-file state they were derived from.
    struct DirectoryScan {
        let hashes: Set<String>
        let entries: [String: FileEntry]
    }

    /// A missing directory has no cache entry; an empty directory has an empty set.
    nonisolated func scanHashes(
        in directory: URL,
        previous: [String: FileEntry] = [:],
    ) async throws -> DirectoryScan? {
        guard let files = try await ModScanner.archiveFiles(in: directory) else { return nil }
        return await withTaskGroup(of: (String, FileEntry)?.self) { group in
            var entries: [String: FileEntry] = [:]
            entries.reserveCapacity(files.count)
            for (index, file) in files.enumerated() {
                guard !Task.isCancelled else { break }
                if index >= Self.hashConcurrency, let result = await group.next(), let entry = result {
                    entries[entry.0] = entry.1
                }
                group.addTask(priority: .utility) {
                    await Self.hashSlots.wait()
                    let entry = Task.isCancelled ? nil : Self.entry(for: file, reusing: previous)
                    await Self.hashSlots.signal()
                    return entry
                }
            }
            for await case let entry? in group {
                entries[entry.0] = entry.1
            }
            return DirectoryScan(hashes: Set(entries.values.lazy.map(\.hash)), entries: entries)
        }
    }

    /// Reuses a stored hash while the file's metadata is unchanged, so one file change costs one read.
    nonisolated private static func entry(
        for file: URL,
        reusing previous: [String: FileEntry],
    ) -> (String, FileEntry)? {
        guard let fingerprint = fingerprint(ofFileAt: file) else { return nil }
        let name = file.lastPathComponent
        if let cached = previous[name], cached.fingerprint == fingerprint {
            return (name, cached)
        }
        guard let hash = try? SHA1Calculator.sha1(ofFileAt: file) else { return nil }
        return (name, FileEntry(hash: hash, fingerprint: fingerprint))
    }

    /// Summarizes the metadata that changes when a file's bytes are replaced: size, mtime, ctime and inode.
    /// The inode keeps atomic replacements detectable when timestamps are coarse; ctime keeps in-place
    /// writes detectable when a tool restores the modification date.
    nonisolated static func fingerprint(ofFileAt url: URL) -> UInt64? {
        // Follow symlinks: the hash reads through them, so their target's metadata is what matters.
        var info = stat()
        guard stat(url.path, &info) == 0 else { return nil }
        var fingerprint: UInt64 = 0xCBF2_9CE4_8422_2325
        for value in [
            UInt64(bitPattern: Int64(info.st_size)),
            UInt64(bitPattern: Int64(info.st_mtimespec.tv_sec)),
            UInt64(bitPattern: Int64(info.st_mtimespec.tv_nsec)),
            UInt64(bitPattern: Int64(info.st_ctimespec.tv_sec)),
            UInt64(bitPattern: Int64(info.st_ctimespec.tv_nsec)),
            UInt64(info.st_ino),
        ] {
            fingerprint = (fingerprint ^ value) &* 0x0000_0100_0000_01B3
        }
        return fingerprint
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
