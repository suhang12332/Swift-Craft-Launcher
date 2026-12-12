//
//  ModsDirectoryTreeWatcher.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import CoreServices
import Foundation

/// Uses one FSEvents stream for the workspace's profile resource directories.
final class ModsDirectoryTreeWatcher {
    private let eventQueue = DispatchQueue(label: "SwiftCraftLauncher.resourceEvents", qos: .utility)
    private var stream: FSEventStreamRef?
    private let handler: ResourceEventHandler
    var profilesDirectory: URL { handler.profilesDirectory }

    init?(profilesDirectory: URL) {
        do {
            try FileManager.default.createDirectory(at: profilesDirectory, withIntermediateDirectories: true)
        } catch {
            AppLog.game.error("Could not watch workspace profiles at \(profilesDirectory.path): \(error.localizedDescription)")
            return nil
        }

        let watchedPath = ModScanner.directoryKey(for: profilesDirectory)
        handler = ResourceEventHandler(watchedPath: watchedPath)
        // The stream owns its callback context, independently of the watcher's lifetime.
        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(handler).toOpaque(),
            retain: { info in
                guard let info else { return nil }
                _ = Unmanaged<ResourceEventHandler>.fromOpaque(info).retain()
                return info
            },
            release: { info in
                guard let info else { return }
                Unmanaged<ResourceEventHandler>.fromOpaque(info).release()
            },
            copyDescription: nil,
        )

        let pathsToWatch = [watchedPath] as CFArray

        stream = FSEventStreamCreate(
            kCFAllocatorDefault,
            { _, info, numEvents, eventPathsPointer, flags, _ in
                guard let info else { return }
                let handler = Unmanaged<ResourceEventHandler>
                    .fromOpaque(info)
                    .takeUnretainedValue()
                let paths = eventPathsPointer.assumingMemoryBound(
                    to: UnsafePointer<CChar>?.self,
                )
                handler.handleEvents(count: Int(numEvents), paths: paths, flags: flags)
            },
            &context,
            pathsToWatch,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            0.5,
            FSEventStreamCreateFlags(kFSEventStreamCreateFlagFileEvents),
        )

        if let stream {
            FSEventStreamSetDispatchQueue(stream, eventQueue)
            if FSEventStreamStart(stream) {
                return
            }
        }
        AppLog.game.error("Could not start FSEvents for workspace profiles at \(profilesDirectory.path)")
        return nil
    }

    deinit {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
    }
}

private final class ResourceEventHandler: Sendable {
    private typealias Changes = [URL: Set<String>]

    private static let resourceFolders = Set(ResourceType.allCases.map(\.folderName).filter { !$0.isEmpty })
    private static let mustRescan = FSEventStreamEventFlags(kFSEventStreamEventFlagMustScanSubDirs)
    private static let itemModified = FSEventStreamEventFlags(kFSEventStreamEventFlagItemModified)

    let profilesDirectory: URL
    private let watchedPathPrefix: String

    init(watchedPath: String) {
        profilesDirectory = URL(fileURLWithPath: watchedPath, isDirectory: true)
        watchedPathPrefix = watchedPath + "/"
    }

    func handleEvents(
        count: Int,
        paths: UnsafePointer<UnsafePointer<CChar>?>,
        flags: UnsafePointer<FSEventStreamEventFlags>,
    ) {
        // Each directory appears once, with the filenames whose contents must be re-read.
        var changes = Changes()
        var recoveryRoot: URL?
        for index in 0 ..< count {
            if flags[index] & Self.mustRescan != 0 {
                recoveryRoot = profilesDirectory
                break
            }
            if let path = paths[index] {
                collectChange(for: String(cString: path), modified: flags[index] & Self.itemModified != 0, into: &changes)
            }
        }
        guard recoveryRoot != nil || !changes.isEmpty else { return }
        Task(priority: .utility) { @Sendable [changes, recoveryRoot] in
            await Self.rebuild(changes, recoveryRoot: recoveryRoot)
        }
    }

    private static func rebuild(_ batch: Changes, recoveryRoot: URL?) async {
        let cache = DIContainer.shared.core.directoryHashCache
        var changes = batch
        if let root = recoveryRoot {
            // Include deleted profiles as well as those still present on disk.
            for directory in await cache.directories(under: root) {
                changes[directory] = []
            }
            let profiles = try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
            for profile in profiles ?? [] where profile.hasDirectoryPath {
                includeProfile(profile, in: &changes)
            }
        }
        let mode: ModScanner.DirectoryHashCache.ScanMode = recoveryRoot == nil ? .incremental : .full
        await withTaskGroup(of: Void.self) { group in
            for (directory, modifiedFiles) in changes {
                group.addTask {
                    _ = try? await cache.hashes(in: directory, mode: mode, modifiedFiles: modifiedFiles)
                }
            }
        }
    }

    private func collectChange(for path: String, modified: Bool, into changes: inout Changes) {
        guard path.hasPrefix(watchedPathPrefix) else { return }
        let components = path.dropFirst(watchedPathPrefix.count).split(separator: "/", maxSplits: 3)
        guard let game = components.first, components.count <= 3 else { return }
        if components.count == 1 {
            Self.includeProfile(profilesDirectory.appendingPathComponent(String(game), isDirectory: true), in: &changes)
            return
        }
        let folder = components[1].lowercased()
        guard Self.resourceFolders.contains(folder) else { return }
        let fileName = components.count == 3 ? String(components[2]) : nil
        if let fileName, !ModScanner.archiveExtensions.contains((fileName as NSString).pathExtension.lowercased()) {
            return
        }
        let directory = profilesDirectory.appendingPathComponent(String(game), isDirectory: true)
            .appendingPathComponent(folder, isDirectory: true)
        if modified, let fileName {
            changes[directory, default: []].insert(fileName)
        } else if changes[directory] == nil {
            changes[directory] = []
        }
    }

    /// Moving a whole profile need not produce individual file events.
    private static func includeProfile(_ profile: URL, in changes: inout Changes) {
        for folder in resourceFolders {
            let directory = profile.appendingPathComponent(folder, isDirectory: true)
            if changes[directory] == nil {
                changes[directory] = []
            }
        }
    }
}
