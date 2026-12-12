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
    struct FileStamp: Equatable {
        /// A rename can change ctime while preserving the file's contents.
        struct ContentID: Hashable {
            let device: dev_t
            let inode: ino_t
            let size: off_t
            let modified: Duration
        }

        let content: ContentID
        let changed: Duration

        init?(_ file: URL) {
            var info = stat()
            guard stat(file.path, &info) == 0 else { return nil }
            content = ContentID(
                device: info.st_dev,
                inode: info.st_ino,
                size: info.st_size,
                modified: .seconds(info.st_mtimespec.tv_sec) + .nanoseconds(info.st_mtimespec.tv_nsec),
            )
            changed = .seconds(info.st_ctimespec.tv_sec) + .nanoseconds(info.st_ctimespec.tv_nsec)
        }
    }

    struct DirectorySnapshot {
        let stamps: [String: FileStamp]
        let digests: [FileStamp.ContentID: String]
        let hashes: Set<String>

        func cachedHash(for name: String, stamp: FileStamp) -> String? {
            // In-place writes can restore mtime and size, but still change ctime.
            if let old = stamps[name], old != stamp {
                return nil
            }
            return digests[stamp.content]
        }
    }

    private static let hashConcurrency = 4
    private static let hashSlots = AsyncSemaphore(value: hashConcurrency)

    nonisolated func indexFiles(
        _ files: [URL],
        reusing previous: DirectorySnapshot?,
        modifiedFiles: Set<String>,
    ) async -> DirectorySnapshot {
        // Also invalidate the old identity if a modified archive was renamed in the same batch.
        let invalidated = Set(modifiedFiles.compactMap { previous?.stamps[$0]?.content })
        var stamps = [String: FileStamp](minimumCapacity: files.count)
        var hashes = [FileStamp.ContentID: String](minimumCapacity: files.count)
        await withTaskGroup(of: (FileStamp.ContentID, String?).self) { group in
            var pending = 0
            for file in files {
                guard !Task.isCancelled else { break }
                guard let stamp = FileStamp(file) else { continue }
                let name = file.lastPathComponent
                stamps[name] = stamp
                if !modifiedFiles.contains(name), !invalidated.contains(stamp.content),
                   let hash = previous?.cachedHash(for: name, stamp: stamp) {
                    hashes[stamp.content] = hash
                    continue
                }
                if pending == Self.hashConcurrency, let (key, value) = await group.next() {
                    hashes[key] = value
                    pending -= 1
                }
                group.addTask(priority: .utility) {
                    await Self.hashSlots.wait()
                    let hash = Task.isCancelled ? nil : try? SHA1Calculator.sha1(ofFileAt: file)
                    await Self.hashSlots.signal()
                    return (stamp.content, hash)
                }
                pending += 1
            }
            for await (key, value) in group {
                hashes[key] = value
            }
        }
        return DirectorySnapshot(stamps: stamps, digests: hashes, hashes: Set(hashes.values))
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
