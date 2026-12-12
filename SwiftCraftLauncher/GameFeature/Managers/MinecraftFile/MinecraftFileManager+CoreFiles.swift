//
//  MinecraftFileManager+CoreFiles.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Core file download extension for MinecraftFileManager.
extension MinecraftFileManager {
    func downloadCoreFiles(plan: CoreDownloadPlan) async throws {
        coreTotalFiles = plan.totalFiles
        let manifest = plan.manifest

        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask {
                try await self.downloadClientJar(manifest: manifest)
            }
            group.addTask {
                try await self.downloadLibraries(plan.libraries, minecraftVersion: manifest.id)
            }
            group.addTask {
                try await self.downloadLoggingConfig(manifest: manifest)
            }

            try await group.waitForAll()
        }
    }

    private func downloadClientJar(
        manifest: MinecraftVersionManifest,
    ) async throws {
        let versionDir = AppPaths.versionsDirectory.appendingPathComponent(
            manifest.id,
        )
        let destinationURL = versionDir.appendingPathComponent(
            "\(manifest.id).jar",
        )

        try await downloadAndSaveFile(
            from: manifest.downloads.client.url,
            to: destinationURL,
            sha1: manifest.downloads.client.sha1,
            fileNameForNotification: "client.jar",
            type: .core,
            i18nKey: "error.download.client_jar_failed",
            errorMessage: "Failed to download client.jar for manifestId=\(manifest.id), url=\(manifest.downloads.client.url.absoluteString)",
        )
    }

    private func downloadLibraries(
        _ libraries: [CoreDownloadPlan.LibraryDownload],
        minecraftVersion: String,
    ) async throws {
        let semaphore = AsyncSemaphore(
            value: DIContainer.shared.ui.gameSettingsManager.concurrentDownloads,
        )

        try await withThrowingTaskGroup(of: Void.self) { group in
            for library in libraries {
                group.addTask {
                    await semaphore.wait()
                    defer { Task { await semaphore.signal() } }

                    try await self.downloadLibrary(
                        library,
                        minecraftVersion: minecraftVersion,
                    )
                }
            }
            try await group.waitForAll()
        }
    }

    private func downloadLibrary(
        _ download: CoreDownloadPlan.LibraryDownload,
        minecraftVersion: String,
    ) async throws {
        let library = download.library
        try await downloadLibraryArtifact(library)
        await incrementCompletedFilesCount(fileName: library.name, type: .core)

        if let native = download.native {
            try await downloadNativeLibrary(
                library: library,
                native: native,
                minecraftVersion: minecraftVersion,
            )
        }
    }

    private func downloadLibraryArtifact(_ library: Library) async throws {
        // Native-only libraries (e.g. LWJGL 2 platforms) have nothing to download
        // here, but still need their native classifiers extracted.
        guard let artifactURL = library.downloads.artifact.url else {
            guard library.natives != nil else {
                throw GlobalError.download(
                    i18nKey: "error.download.missing_library_url",
                    level: .notification,
                    message: "Library artifact URL is nil for \(library.name)",
                )
            }
            return
        }

        let destinationURL: URL
        if let existingPath = library.downloads.artifact.path {
            if existingPath.hasPrefix("/") {
                destinationURL = URL(fileURLWithPath: existingPath)
            } else {
                destinationURL = AppPaths.librariesDirectory
                    .appendingPathComponent(existingPath)
            }
        } else {
            let fullPath = CommonService.convertMavenCoordinateToPath(library.name)
            destinationURL = URL(fileURLWithPath: fullPath)
        }

        try await downloadAndSaveFile(
            from: artifactURL,
            to: destinationURL,
            sha1: library.downloads.artifact.sha1,
            type: .core,
            i18nKey: "error.download.library_failed",
            errorMessage: "Failed to download library \(library.name) from \(artifactURL.absoluteString)",
        )
    }

    private func downloadNativeLibrary(
        library: Library,
        native: CoreDownloadPlan.NativeDownload,
        minecraftVersion: String,
    ) async throws {
        let nativeArtifact = native.artifact
        let nativesDir = AppPaths.nativesDirectory.appendingPathComponent(minecraftVersion)

        let destinationURL: URL
        if let existingPath = nativeArtifact.path {
            if existingPath.hasPrefix("/") {
                destinationURL = URL(fileURLWithPath: existingPath)
            } else {
                destinationURL = nativesDir.appendingPathComponent(existingPath)
            }
        } else {
            let relativePath = CommonService.mavenCoordinateToRelativePath(library.name)
                ?? "\(library.name.replacingOccurrences(of: ":", with: "-")).jar"
            destinationURL = nativesDir.appendingPathComponent(relativePath)
        }

        guard let nativeURL = nativeArtifact.url else {
            throw GlobalError.download(
                i18nKey: "error.download.missing_native_url",
                level: .notification,
                message: "Native artifact URL is nil for \(library.name), classifier=\(native.classifier)",
            )
        }

        // Reuse of an existing file (including SHA1 verification) is handled by
        // the download layer, so a corrupt native jar gets re-downloaded here.
        try await downloadAndSaveFile(
            from: nativeURL,
            to: destinationURL,
            sha1: nativeArtifact.sha1,
            fileNameForNotification: library.name,
            type: .core,
            i18nKey: "error.download.native_library_failed",
            errorMessage: "Failed to download native library \(library.name) from \(nativeURL.absoluteString)",
        )

        try FileManager.default.createDirectory(at: nativesDir, withIntermediateDirectories: true)

        if destinationURL.pathExtension == "jar" {
            try extractNativeLibrary(
                jarURL: destinationURL,
                nativesDir: nativesDir,
                excludePatterns: library.extract?.exclude ?? [],
            )
        }
    }

    private func extractNativeLibrary(
        jarURL: URL,
        nativesDir: URL,
        excludePatterns: [String],
    ) throws {
        let fm = FileManager.default
        let temporary = try TemporaryDirectory(purpose: .minecraftNativeExtraction)
        defer { temporary.remove() }

        let tempDir = temporary.url

        try fm.unzipItem(at: jarURL, to: tempDir)

        guard let enumerator = fm.enumerator(
            at: tempDir,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles],
        ) else {
            return
        }

        while let fileURL = enumerator.nextObject() as? URL {
            let relativePath = fileURL.path.replacingOccurrences(of: tempDir.path + "/", with: "")

            if excludePatterns.contains(where: { pattern in
                let p = pattern.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
                let r = relativePath.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
                return r == p || r.hasPrefix(p + "/")
            }) {
                continue
            }

            let isDirectory = (try? fileURL.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
            if isDirectory {
                continue
            }

            let ext = fileURL.pathExtension.lowercased()
            guard ext == "dylib" || ext == "jnilib" else {
                continue
            }

            let fileName = fileURL.lastPathComponent
            let destination = nativesDir.appendingPathComponent(fileName)

            if fm.fileExists(atPath: destination.path) {
                try fm.removeItem(at: destination)
            }

            try fm.copyItem(at: fileURL, to: destination)
        }
    }

    private func downloadLoggingConfig(
        manifest: MinecraftVersionManifest,
    ) async throws {
        let loggingFile = manifest.logging.client.file
        let versionDir = AppPaths.versionsDirectory.appendingPathComponent(manifest.id)

        let destinationURL = versionDir.appendingPathComponent(loggingFile.id)

        try await downloadAndSaveFile(
            from: loggingFile.url,
            to: destinationURL,
            sha1: loggingFile.sha1,
            fileNameForNotification: "logging.config",
            type: .core,
            i18nKey: "error.download.logging_config_failed",
            errorMessage: "Failed to download logging config \(loggingFile.id) for manifestId=\(manifest.id)",
        )
    }
}
