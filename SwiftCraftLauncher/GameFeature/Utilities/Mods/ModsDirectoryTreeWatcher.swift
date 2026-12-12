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
    private static let resourceFolders = Set(ResourceType.allCases.map(\.folderName).filter { !$0.isEmpty })

    private var stream: FSEventStreamRef?
    private let profilesDirectory: URL
    private let watchedPathPrefix: String

    init?(profilesDirectory: URL) {
        do {
            try FileManager.default.createDirectory(at: profilesDirectory, withIntermediateDirectories: true)
        } catch {
            AppLog.game.error("Could not watch workspace profiles at \(profilesDirectory.path): \(error.localizedDescription)")
            return nil
        }

        self.profilesDirectory = profilesDirectory
        let values = try? profilesDirectory.resourceValues(forKeys: [.canonicalPathKey])
        let watchedPath = values?.canonicalPath ?? profilesDirectory.path
        // FSEvents can report /private/var for a workspace configured under /var.
        watchedPathPrefix = watchedPath + "/"

        var context = FSEventStreamContext(
            version: 0,
            info: UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque()),
            retain: nil,
            release: nil,
            copyDescription: nil,
        )

        let pathsToWatch = [watchedPath] as CFArray

        stream = FSEventStreamCreate(
            kCFAllocatorDefault,
            { _, info, numEvents, eventPathsPointer, _, _ in
                guard let info else { return }
                let watcher = Unmanaged<ModsDirectoryTreeWatcher>
                    .fromOpaque(info)
                    .takeUnretainedValue()
                let paths = eventPathsPointer.assumingMemoryBound(
                    to: UnsafePointer<CChar>?.self,
                )
                for i in 0 ..< Int(numEvents) {
                    if let cPath = paths[i] {
                        watcher.handleEvent(path: String(cString: cPath))
                    }
                }
            },
            &context,
            pathsToWatch,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            0.5,
            FSEventStreamCreateFlags(kFSEventStreamCreateFlagFileEvents),
        )

        if let stream {
            FSEventStreamSetDispatchQueue(stream, DispatchQueue.main)
            if FSEventStreamStart(stream) { return }
        }
        AppLog.game.error("Could not start FSEvents for workspace profiles at \(profilesDirectory.path)")
        return nil
    }

    private func handleEvent(path: String) {
        guard path.hasPrefix(watchedPathPrefix) else { return }
        // profiles/<game>/<resource folder>/<file>
        let components = path.dropFirst(watchedPathPrefix.count).split(separator: "/", maxSplits: 3)
        guard components.count == 3 else { return }
        let folder = components[1].lowercased()
        guard Self.resourceFolders.contains(folder) else { return }
        let fileExtension = (String(components[2]) as NSString).pathExtension.lowercased()
        guard ModScanner.archiveExtensions.contains(fileExtension) else { return }
        let gameName = String(components[0])
        let directory = profilesDirectory.appendingPathComponent(gameName, isDirectory: true)
            .appendingPathComponent(folder, isDirectory: true)
        DIContainer.shared.core.modScanner.scheduleDirectoryHashRebuild(
            standardizedDirectoryURL: directory.standardizedFileURL,
            gameNameHint: gameName,
        )
    }

    deinit {
        guard let stream else { return }
        let teardown = {
            FSEventStreamStop(stream)
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
        }
        if Thread.isMainThread {
            teardown()
        } else {
            DispatchQueue.main.sync(execute: teardown)
        }
    }
}
