//
//  ModScanner+InstallationCache.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

extension ModScanner {
    /// A directory has one writer. Reads join its scan; changes during a scan request one more pass.
    actor DirectoryHashCache {
        enum ScanMode {
            case cached
            case incremental
            case full
        }

        private struct Scan {
            let task: Task<Set<String>, Error>
            var pendingMode: ScanMode?
            var modifiedFiles: Set<String>
        }

        private var snapshots: [String: DirectorySnapshot] = [:]
        private var scans: [String: Scan] = [:]

        func cachedHash(for file: URL) async -> String? {
            let key = ModScanner.directoryKey(for: file.deletingLastPathComponent())
            if let scan = scans[key], case .failure = await scan.task.result {
                return nil
            }
            guard let snapshot = snapshots[key], let stamp = FileStamp(file) else { return nil }
            return snapshot.cachedHash(for: file.lastPathComponent, stamp: stamp)
        }

        private func directoryKeys(under root: String) -> Set<String> {
            let prefix = root + "/"
            return Set(snapshots.keys).union(scans.keys).filter { $0 == root || $0.hasPrefix(prefix) }
        }

        func directories(under root: URL) -> [URL] {
            directoryKeys(under: ModScanner.directoryKey(for: root)).map { URL(fileURLWithPath: $0, isDirectory: true) }
        }

        func removeEntries(under root: URL) {
            let rootKey = ModScanner.directoryKey(for: root)
            for key in directoryKeys(under: rootKey) {
                scans.removeValue(forKey: key)?.task.cancel()
                snapshots[key] = nil
            }
        }

        func hashes(
            in directory: URL,
            mode: ScanMode = .cached,
            modifiedFiles: Set<String> = [],
        ) async throws -> Set<String> {
            try Task.checkCancellation()
            // Reads must not return stale hashes after deletion. Events still need the missing path's key.
            guard let key = mode == .cached ? ModScanner.existingDirectoryKey(for: directory)
                : ModScanner.directoryKey(for: directory) else { return [] }
            if let scan = scans[key] {
                // A read only joins. An incremental refresh must never downgrade a full recovery.
                if mode != .cached, scan.pendingMode != .full {
                    scans[key]?.pendingMode = mode
                    scans[key]?.modifiedFiles.formUnion(modifiedFiles)
                }
                return try await scan.task.value
            }
            if mode == .cached, let hashes = snapshots[key]?.hashes {
                return hashes
            }

            let task = Task(priority: .utility) {
                try await rebuild(directory, key: key)
            }
            scans[key] = Scan(task: task, pendingMode: mode, modifiedFiles: modifiedFiles)
            return try await task.value
        }

        private func rebuild(_ directory: URL, key: String) async throws -> Set<String> {
            try Task.checkCancellation()
            let previous = snapshots[key]
            var next = previous
            var notify = false
            do {
                while let scan = scans[key], let mode = scan.pendingMode {
                    scans[key]?.pendingMode = nil
                    scans[key]?.modifiedFiles = []
                    if let files = try await ModScanner.archiveFiles(in: directory) {
                        next = await indexFiles(files, reusing: mode == .full ? nil : next, modifiedFiles: scan.modifiedFiles)
                    } else {
                        next = nil
                    }
                    try Task.checkCancellation()
                    notify = mode != .cached
                }
            } catch {
                // A cancelled workspace's task must not remove a newer scan for the same path.
                if !Task.isCancelled {
                    scans[key] = nil
                }
                throw error
            }

            scans[key] = nil
            snapshots[key] = next
            if notify, previous?.hashes != next?.hashes {
                await Self.notifyLocalResourceChanged(in: directory)
            }
            return next?.hashes ?? []
        }
    }
}
