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
            case full
        }

        private struct Scan {
            let task: Task<Set<String>, Error>
            var pendingMode: ScanMode?
        }

        private var snapshots: [String: Set<String>] = [:]
        private var scans: [String: Scan] = [:]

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

        /// File events maintain existing snapshots. Only an explicit lookup starts the first scan.
        func directoryDidChange(_ directory: URL) async {
            guard !Task.isCancelled else { return }
            let key = ModScanner.directoryKey(for: directory)
            guard snapshots[key] != nil || scans[key] != nil else {
                await Self.notifyLocalResourceChanged(in: directory)
                return
            }
            _ = try? await hashes(in: directory, key: key, mode: .full)
        }

        func hashes(in directory: URL, mode: ScanMode = .cached) async throws -> Set<String> {
            try Task.checkCancellation()
            // Reads must not return stale hashes after deletion. Events still need the missing path's key.
            guard let key = mode == .cached ? ModScanner.existingDirectoryKey(for: directory)
                : ModScanner.directoryKey(for: directory) else { return [] }
            return try await hashes(in: directory, key: key, mode: mode)
        }

        private func hashes(in directory: URL, key: String, mode: ScanMode) async throws -> Set<String> {
            if let scan = scans[key] {
                if mode == .full {
                    scans[key]?.pendingMode = .full
                }
                return try await scan.task.value
            }
            if mode == .cached, let hashes = snapshots[key] {
                return hashes
            }

            let task = Task(priority: .utility) {
                try await rebuild(directory, key: key)
            }
            scans[key] = Scan(task: task, pendingMode: mode)
            return try await task.value
        }

        private func rebuild(_ directory: URL, key: String) async throws -> Set<String> {
            try Task.checkCancellation()
            let previous = snapshots[key]
            var next: Set<String>?
            var notify = false
            do {
                while let mode = scans[key]?.pendingMode {
                    scans[key]?.pendingMode = nil
                    next = try await scanHashes(in: directory)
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
            if notify, previous != next {
                await Self.notifyLocalResourceChanged(in: directory)
            }
            return next ?? []
        }
    }
}
