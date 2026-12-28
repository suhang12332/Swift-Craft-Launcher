//
//  JavaRuntimeDownloader.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import ZIPFoundation

/// Downloads and installs Java runtime distributions.
class JavaRuntimeDownloader: @unchecked Sendable {
    private let progressActor = ProgressActor()
    private let cancelActor = CancelActor()

    func setProgressCallback(_ callback: @escaping @Sendable (String, Int, Int) -> Void) {
        Task {
            await progressActor.setCallback(callback)
        }
    }

    func setCancelCallback(_ callback: @escaping @Sendable () -> Bool) {
        Task {
            await cancelActor.setCallback(callback)
        }
    }

    func downloadJavaRuntime(for version: String) async throws {
        if let bundledVersionURL = DIContainer.shared.system.javaRuntimeService.specialJavaRuntimeURL(for: version) {
            try await downloadBundledJavaRuntime(version: version, url: bundledVersionURL)
            return
        }

        let manifestURL = try await DIContainer.shared.system.javaRuntimeService.getManifestURL(for: version)
        let files = try await loadManifestFiles(from: manifestURL)
        let targetDirectory = try prepareRuntimeDirectory(for: version)

        let totalFiles = files
            .compactMap { _, fileInfo -> Int? in
                guard let fileData = fileInfo as? [String: Any],
                      let fileType = fileData["type"] as? String,
                      fileType == "file" else {
                    return nil
                }
                return 1
            }
            .reduce(0, +)

        let semaphore = AsyncSemaphore(
            value: DIContainer.shared.ui.gameSettingsManager.concurrentDownloads,
        )

        let counter = AtomicCounter()

        try await withThrowingTaskGroup(of: Void.self) { group in
            for (filePath, fileInfo) in files {
                guard let fileData = fileInfo as? [String: Any],
                      let downloads = fileData["downloads"] as? [String: Any] else {
                    continue
                }

                let fileType = fileData["type"] as? String
                let isExecutable = fileData["executable"] as? Bool ?? false

                guard let raw = downloads["raw"] as? [String: Any],
                      let fileURL = raw["url"] as? String else {
                    continue
                }

                let expectedSHA1 = raw["sha1"] as? String
                let localFilePath = targetDirectory.appendingPathComponent(filePath)

                group.addTask { @Sendable [progressActor, cancelActor, self] in
                    if await cancelActor.shouldCancel() {
                        AppLog.game.info("Java download cancelled")
                        throw GlobalError.download(
                            i18nKey: "error.download.cancelled",
                            level: .notification,
                            message: "Java runtime download cancelled by user",
                        )
                    }

                    await semaphore.wait()
                    defer { Task { await semaphore.signal() } }

                    _ = try await DownloadManager.downloadFile(
                        urlString: fileURL,
                        destinationURL: localFilePath,
                        expectedSha1: expectedSHA1,
                    )

                    if fileType == "file", isExecutable {
                        try setExecutablePermission(for: localFilePath)
                    }

                    if fileType == "file" {
                        let completed = await counter.increment()
                        await progressActor.callProgressUpdate(filePath, completed, totalFiles)
                    }
                }
            }
            try await group.waitForAll()
        }
    }

    private func loadManifestFiles(from manifestURL: String) async throws -> [String: Any] {
        let manifestData = try await APIClient.get(urlString: manifestURL)
        guard let manifest = try JSONSerialization.jsonObject(with: manifestData) as? [String: Any],
              let files = manifest["files"] as? [String: Any] else {
            throw GlobalError.validation(
                i18nKey: "error.validation.manifest_parse_failed",
                level: .notification,
                message: "failed to parse Java runtime manifest from URL: \(manifestURL)",
            )
        }
        return files
    }

    private func prepareRuntimeDirectory(for version: String) throws -> URL {
        let targetDirectory = AppPaths.runtimeDirectory.appendingPathComponent(version)
        if FileManager.default.fileExists(atPath: targetDirectory.path) {
            try FileManager.default.removeItem(at: targetDirectory)
        }
        try FileManager.default.createDirectory(at: targetDirectory, withIntermediateDirectories: true)
        return targetDirectory
    }

    private func setExecutablePermission(for filePath: URL) throws {
        let fileManager = FileManager.default

        let currentAttributes = try fileManager.attributesOfItem(atPath: filePath.path)
        var currentPermissions = currentAttributes[.posixPermissions] as? UInt16 ?? 0o644

        currentPermissions |= 0o111

        try fileManager.setAttributes([.posixPermissions: currentPermissions], ofItemAtPath: filePath.path)
    }

    private func downloadBundledJavaRuntime(version: String, url: URL) async throws {
        let targetDirectory = AppPaths.runtimeDirectory.appendingPathComponent(version)
        if FileManager.default.fileExists(atPath: targetDirectory.path) {
            try FileManager.default.removeItem(at: targetDirectory)
        }
        try FileManager.default.createDirectory(at: targetDirectory, withIntermediateDirectories: true)

        let tempZipPath = targetDirectory.appendingPathComponent("temp_java.zip")

        try await downloadZipWithProgress(
            from: url,
            to: tempZipPath,
            fileName: "\(version).zip",
        )

        try extractAndProcessBundledJavaRuntime(
            zipPath: tempZipPath,
            targetDirectory: targetDirectory,
        )

        await progressActor.callProgressUpdate("Java runtime \(version) installation complete", 1, 1)
    }

    private func extractAndProcessBundledJavaRuntime(zipPath: URL, targetDirectory: URL) throws {
        let fileManager = FileManager.default

        let finalJreBundlePath = targetDirectory.appendingPathComponent("jre.bundle")

        if fileManager.fileExists(atPath: finalJreBundlePath.path) {
            try fileManager.removeItem(at: finalJreBundlePath)
        }

        do {
            try extractSpecificFolderFromZip(
                zipPath: zipPath,
                destinationPath: finalJreBundlePath,
            )
        } catch {
            AppLog.game.error("Failed to extract Java runtime: \(error.localizedDescription)")

            throw GlobalError.installation(
                i18nKey: "error.validation.extract_failed",
                level: .notification,
                message: "failed to extract Java runtime from \(zipPath.path), error: \(error.localizedDescription)",
            )
        }

        try? fileManager.removeItem(at: zipPath)
    }

    private func extractSpecificFolderFromZip(zipPath: URL, destinationPath: URL) throws {
        let fileManager = FileManager.default

        let archive: Archive
        do {
            archive = try Archive(url: zipPath, accessMode: .read)
        } catch {
            throw GlobalError.installation(
                i18nKey: "error.validation.cannot_open_zip",
                level: .notification,
                message: "cannot open zip file: \(zipPath.path), error: \(error.localizedDescription)",
            )
        }

        var targetFolderEntries: [Entry] = []
        var targetFolderPrefix: String?

        for entry in archive {
            if targetFolderPrefix == nil {
                targetFolderPrefix = Self.zuluPrefix(in: entry.path)
            }

            if let prefix = targetFolderPrefix, entry.path.hasPrefix(prefix) {
                targetFolderEntries.append(entry)
            }
        }

        guard !targetFolderEntries.isEmpty, let prefix = targetFolderPrefix else {
            throw GlobalError.installation(
                i18nKey: "error.validation.zulu_folder_not_found_in_zip",
                level: .notification,
                message: "no zulu JRE folder found in zip: \(zipPath.path)",
            )
        }

        for entry in targetFolderEntries {
            try extractEntry(entry, from: archive, prefix: prefix, to: destinationPath, fileManager: fileManager)
        }
    }

    /// Returns the archive folder prefix for a path containing a Zulu JRE folder component.
    static func zuluPrefix(in path: String) -> String? {
        let pathComponents = path.split(separator: "/")
        for (index, component) in pathComponents.enumerated()
            where component.hasPrefix("zulu-") && component.contains(".jre") {
            return pathComponents[0 ... index].joined(separator: "/") + "/"
        }
        return nil
    }

    private func extractEntry(
        _ entry: Entry,
        from archive: Archive,
        prefix: String,
        to destinationPath: URL,
        fileManager: FileManager,
    ) throws {
        guard entry.type != .symlink else { return }

        let relativePath = String(entry.path.dropFirst(prefix.count))
        let outputPath = destinationPath.appendingPathComponent(relativePath)

        do {
            switch entry.type {
            case .directory:
                try fileManager.createDirectory(at: outputPath, withIntermediateDirectories: true)
            case .file:
                try fileManager.createDirectory(
                    at: outputPath.deletingLastPathComponent(),
                    withIntermediateDirectories: true,
                )
                _ = try archive.extract(entry, to: outputPath)
            default:
                break
            }
        } catch {
            if isUncontainedSymlink(error) {
                return
            }
            AppLog.game.error("Extraction failed: \(entry.path) - \(error.localizedDescription)")
            throw error
        }
    }

    private func isUncontainedSymlink(_ error: Error) -> Bool {
        guard let archiveError = error as? Archive.ArchiveError else { return false }
        return String(describing: archiveError) == "uncontainedSymlink"
    }

    private func downloadZipWithProgress(from url: URL, to destinationURL: URL, fileName: String) async throws {
        let progressCallback: @Sendable (Int64, Int64) -> Void = { [progressActor] downloadedBytes, totalBytes in
            Task {
                await progressActor.callProgressUpdate(fileName, Int(downloadedBytes), Int(totalBytes))
            }
        }
        _ = try await DownloadManager.downloadFile(
            urlString: url.absoluteString,
            destinationURL: destinationURL,
            progressHandler: progressCallback,
        )
    }
}

private actor ProgressActor {
    private var callback: (@Sendable (String, Int, Int) -> Void)?

    func setCallback(_ callback: @escaping @Sendable (String, Int, Int) -> Void) {
        self.callback = callback
    }

    func callProgressUpdate(_ fileName: String, _ completed: Int, _ total: Int) {
        callback?(fileName, completed, total)
    }
}

private actor CancelActor {
    private var callback: (@Sendable () -> Bool)?

    func setCallback(_ callback: @escaping @Sendable () -> Bool) {
        self.callback = callback
    }

    func shouldCancel() -> Bool {
        callback?() ?? false
    }
}
