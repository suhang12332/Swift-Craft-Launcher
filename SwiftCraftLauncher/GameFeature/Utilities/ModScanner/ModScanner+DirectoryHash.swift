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
    /// Include ctime even across renames: an in-place edit can preserve both size and mtime.
    struct FileStamp: Hashable {
        let device: dev_t
        let inode: ino_t
        let size: off_t
        let modified: Duration
        let changed: Duration

        init?(_ file: URL) {
            var info = stat()
            guard stat(file.path, &info) == 0 else { return nil }
            device = info.st_dev
            inode = info.st_ino
            size = info.st_size
            modified = .seconds(info.st_mtimespec.tv_sec) + .nanoseconds(info.st_mtimespec.tv_nsec)
            changed = .seconds(info.st_ctimespec.tv_sec) + .nanoseconds(info.st_ctimespec.tv_nsec)
        }
    }

    struct DirectorySnapshot {
        let digests: [FileStamp: String]
        let hashes: Set<String>
    }

    private static let hashConcurrency = 4
    private static let hashSlots = AsyncSemaphore(value: hashConcurrency)

    nonisolated func indexFiles(_ files: [URL], reusing previous: DirectorySnapshot?) async -> DirectorySnapshot {
        var digests = [FileStamp: String](minimumCapacity: files.count)
        await withTaskGroup(of: (FileStamp, String?).self) { group in
            var pending = 0
            for file in files {
                guard !Task.isCancelled else { break }
                guard let stamp = FileStamp(file) else { continue }
                if let hash = previous?.digests[stamp] {
                    digests[stamp] = hash
                    continue
                }
                if pending == Self.hashConcurrency, let (key, value) = await group.next() {
                    digests[key] = value
                    pending -= 1
                }
                group.addTask(priority: .utility) {
                    await Self.hashSlots.wait()
                    let hash = Task.isCancelled ? nil : try? SHA1Calculator.sha1(ofFileAt: file)
                    await Self.hashSlots.signal()
                    return (stamp, hash)
                }
                pending += 1
            }
            for await (key, value) in group {
                digests[key] = value
            }
        }
        return DirectorySnapshot(digests: digests, hashes: Set(digests.values))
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
