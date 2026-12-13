//
//  ModsDirectoryTreeWatcher.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import CoreServices
import Foundation

/// One FSEvents stream covers the workspace's profile resource folders, including newly created ones.
final class ModsDirectoryTreeWatcher {
    private let eventQueue = DispatchQueue(label: "SwiftCraftLauncher.resourceEvents", qos: .utility)
    private var stream: FSEventStreamRef?
    private let handler: ResourceEventHandler
    var profilesDirectory: URL { handler.profilesDirectory }
    var profilesDirectoryKey: String { handler.watchedPath }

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
            FSEventStreamCreateFlags(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagWatchRoot),
        )

        if let stream {
            FSEventStreamSetDispatchQueue(stream, eventQueue)
            if FSEventStreamStart(stream) {
                return
            }
        }
        AppLog.game.error("Could not start FSEvents for workspace profiles at \(watchedPath)")
        return nil
    }

    deinit {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
    }
}

final class ResourceEventHandler: Sendable {
    typealias Changes = Set<URL>

    private static let resourceFolders = Set(ResourceType.allCases.map(\.folderName).filter { !$0.isEmpty })
    private static let mustRescan = FSEventStreamEventFlags(
        kFSEventStreamEventFlagMustScanSubDirs | kFSEventStreamEventFlagUserDropped
            | kFSEventStreamEventFlagKernelDropped | kFSEventStreamEventFlagRootChanged,
    )
    private static let itemIsFile = FSEventStreamEventFlags(kFSEventStreamEventFlagItemIsFile)

    let profilesDirectory: URL
    let watchedPath: String
    private let watchedPathPrefix: String

    init(watchedPath: String) {
        self.watchedPath = watchedPath
        profilesDirectory = URL(fileURLWithPath: watchedPath, isDirectory: true)
        watchedPathPrefix = watchedPath + "/"
    }

    fileprivate func handleEvents(
        count: Int,
        paths: UnsafePointer<UnsafePointer<CChar>?>,
        flags: UnsafePointer<FSEventStreamEventFlags>,
    ) {
        var changes = Changes()
        var recoverWorkspace = false
        for index in 0 ..< count {
            if flags[index] & Self.mustRescan != 0 {
                // Full recovery supersedes any file changes collected earlier in this batch.
                changes.removeAll()
                recoverWorkspace = true
                break
            }
            if let path = paths[index] {
                collectChange(for: String(cString: path), flags: flags[index], into: &changes)
            }
        }
        guard recoverWorkspace || !changes.isEmpty else { return }
        Task(priority: .utility) { [changes, recoverWorkspace] in
            await self.processChanges(changes, recoverWorkspace: recoverWorkspace)
        }
    }

    private func processChanges(_ batch: Changes, recoverWorkspace: Bool) async {
        let cache = DIContainer.shared.core.directoryHashCache
        var changes = batch
        if recoverWorkspace {
            // Include deleted profiles as well as those still present on disk.
            changes.formUnion(await cache.directories(under: profilesDirectory))
            let profiles = try? FileManager.default.contentsOfDirectory(
                at: profilesDirectory,
                includingPropertiesForKeys: nil,
            )
            for profile in profiles ?? [] {
                var isDirectory: ObjCBool = false
                guard FileManager.default.fileExists(atPath: profile.path, isDirectory: &isDirectory),
                      isDirectory.boolValue else { continue }
                Self.includeProfile(profile, in: &changes)
            }
        }
        await withTaskGroup(of: Void.self) { group in
            for directory in changes {
                group.addTask {
                    await cache.directoryDidChange(directory)
                }
            }
        }
    }

    func collectChange(
        for path: String,
        flags: FSEventStreamEventFlags,
        into changes: inout Changes,
    ) {
        guard path.hasPrefix(watchedPathPrefix) else { return }
        let components = path.dropFirst(watchedPathPrefix.count).split(separator: "/", maxSplits: 3)
        guard let game = components.first, components.count <= 3 else { return }
        if components.count == 1 {
            guard flags & Self.itemIsFile == 0 else { return }
            Self.includeProfile(
                profilesDirectory.appendingPathComponent(String(game), isDirectory: true),
                in: &changes,
            )
            return
        }
        let folder = components[1].lowercased()
        guard Self.resourceFolders.contains(folder) else { return }
        if components.count == 3, !ModScanner.archiveExtensions.contains((path as NSString).pathExtension.lowercased()) {
            return
        }
        let directory = profilesDirectory.appendingPathComponent(String(game), isDirectory: true)
            .appendingPathComponent(folder, isDirectory: true)
        changes.insert(directory)
    }

    /// Moving a whole profile need not produce individual file events.
    private static func includeProfile(_ profile: URL, in changes: inout Changes) {
        for folder in resourceFolders {
            changes.insert(profile.appendingPathComponent(folder, isDirectory: true))
        }
    }
}
