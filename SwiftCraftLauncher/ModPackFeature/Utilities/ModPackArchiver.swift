//
//  ModPackArchiver.swift
//  ModPackFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import ZIPFoundation

/// Archives a modpack directory into a zip-based modpack archive.
enum ModPackArchiver {
    /// Creates a modpack archive from a temporary directory.
    /// - Parameters:
    ///   - tempDir: The temporary directory containing the manifest and overrides.
    ///   - outputPath: The destination file path for the archive.
    ///   - rootFiles: The root-level files to include.
    static func archive(
        tempDir: URL,
        outputPath: URL,
        rootFiles: [String],
    ) throws {
        if Task.isCancelled {
            throw CancellationError()
        }

        if FileManager.default.fileExists(atPath: outputPath.path) {
            try FileManager.default.removeItem(at: outputPath)
        }

        let archive: Archive
        do {
            archive = try Archive(url: outputPath, accessMode: .create)
        } catch {
            throw GlobalError.fileSystem(
                i18nKey: "error.modpack.export.archive_creation_failed",
                level: .notification,
                message: "Failed to create archive at \(outputPath.path): \(error.localizedDescription)",
            )
        }

        for fileName in rootFiles {
            if Task.isCancelled {
                throw CancellationError()
            }
            let filePath = tempDir.appendingPathComponent(fileName)
            if FileManager.default.fileExists(atPath: filePath.path) {
                try autoreleasepool {
                    try archive.addEntry(
                        with: fileName,
                        fileURL: filePath,
                        compressionMethod: .deflate,
                    )
                }
            }
        }

        let overridesDir = AppPaths.overridesDirectory(in: tempDir)
        if FileManager.default.fileExists(atPath: overridesDir.path) {
            let overridesEnumerator = FileManager.default.enumerator(
                at: overridesDir,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles],
            )

            let overridesDirPath = (overridesDir.path as NSString).standardizingPath
            let overridesDirPathWithSlash = overridesDirPath.hasSuffix("/")
                ? overridesDirPath
                : overridesDirPath + "/"

            while let fileURL = overridesEnumerator?.nextObject() as? URL {
                if Task.isCancelled {
                    throw CancellationError()
                }
                if let isRegularFile = try? fileURL.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile,
                   isRegularFile {
                    let filePath = (fileURL.path as NSString).standardizingPath

                    guard filePath.hasPrefix(overridesDirPathWithSlash) else {
                        AppLog.modPack.error("File path is not within overrides directory: \(filePath)")
                        continue
                    }

                    let relativeToOverrides = String(filePath.dropFirst(overridesDirPathWithSlash.count))
                    let relativePath = "\(AppConstants.OverrideDirectoryNames.overrides)/\(relativeToOverrides)"

                    try autoreleasepool {
                        try archive.addEntry(
                            with: relativePath,
                            fileURL: fileURL,
                            compressionMethod: .deflate,
                        )
                    }
                }
            }
        }
    }
}
