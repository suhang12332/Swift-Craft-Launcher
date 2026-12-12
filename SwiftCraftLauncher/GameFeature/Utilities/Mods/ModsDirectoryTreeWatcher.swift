//
//  ModsDirectoryTreeWatcher.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import CoreServices
import Foundation

/// One FSEvents stream covers the selected game's resource folders, including newly created ones.
final class ModsDirectoryTreeWatcher {
    private let eventQueue = DispatchQueue(label: "SwiftCraftLauncher.resourceEvents", qos: .utility)
    private var stream: FSEventStreamRef?
    private let handler: ResourceEventHandler
    var profileKey: String { handler.profile.path }

    init?(profileDirectory: URL) {
        guard let watchedPath = ModScanner.existingDirectoryKey(for: profileDirectory) else { return nil }
        handler = ResourceEventHandler(profile: URL(fileURLWithPath: watchedPath, isDirectory: true))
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
        AppLog.game.error("Could not start FSEvents for game profile at \(watchedPath)")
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

    let profile: URL
    private let watchedPathPrefix: String

    init(profile: URL) {
        self.profile = profile
        watchedPathPrefix = profile.path + "/"
    }

    fileprivate func handleEvents(
        count: Int,
        paths: UnsafePointer<UnsafePointer<CChar>?>,
        flags: UnsafePointer<FSEventStreamEventFlags>,
    ) {
        var changes = Changes()
        for index in 0 ..< count {
            if flags[index] & Self.mustRescan != 0 {
                changes = Set(Self.resourceFolders.map { profile.appendingPathComponent($0, isDirectory: true) })
                break
            }
            if let path = paths[index] {
                collectChange(for: String(cString: path), into: &changes)
            }
        }
        guard !changes.isEmpty else { return }
        Task(priority: .utility) { [changes] in
            let cache = DIContainer.shared.core.directoryHashCache
            await withTaskGroup(of: Void.self) { group in
                for directory in changes {
                    group.addTask { await cache.directoryDidChange(directory) }
                }
            }
        }
    }

    func collectChange(for path: String, into changes: inout Changes) {
        guard path.hasPrefix(watchedPathPrefix) else { return }
        let components = path.dropFirst(watchedPathPrefix.count).split(separator: "/", maxSplits: 2)
        guard let folder = components.first?.lowercased(), Self.resourceFolders.contains(folder), components.count <= 2 else { return }
        if components.count == 2, !ModScanner.archiveExtensions.contains((path as NSString).pathExtension.lowercased()) {
            return
        }
        changes.insert(profile.appendingPathComponent(folder, isDirectory: true))
    }
}
