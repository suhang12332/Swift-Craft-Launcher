//
//  InstanceFileCopier.swift
//  ModPackFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Copies files and directories for modpack installation, with optional filtering.
enum InstanceFileCopier {
    /// Recursively copies files from a source directory to a target directory.
    /// - Parameters:
    ///   - sourceDirectory: The directory to copy from.
    ///   - targetDirectory: The directory to copy to.
    ///   - fileFilter: An optional filter for file relative paths.
    ///   - onProgress: A closure called with (fileName, completed, total).
    static func copyDirectory(
        from sourceDirectory: URL,
        to targetDirectory: URL,
        fileFilter: ((String) -> Bool)? = nil,
        onProgress: ((String, Int, Int) -> Void)?,
    ) async throws {
        let allFiles = try getAllFiles(in: sourceDirectory)
        try await copyFiles(
            allFiles,
            from: sourceDirectory,
            to: targetDirectory,
            fileFilter: fileFilter,
            onProgress: onProgress,
        )
    }

    /// Copies a pre-scanned list of files, avoiding a second directory walk
    /// when the caller already enumerated the source.
    static func copyFiles(
        _ allFiles: [URL],
        from sourceDirectory: URL,
        to targetDirectory: URL,
        fileFilter: ((String) -> Bool)? = nil,
        onProgress: ((String, Int, Int) -> Void)?,
    ) async throws {
        let fileManager = FileManager.default

        try fileManager.createDirectory(
            at: targetDirectory,
            withIntermediateDirectories: true,
        )

        let standardizedSourceURL = sourceDirectory.resolvingSymlinksInPath()
        let sourcePath = getNormalizedPath(standardizedSourceURL.path)

        let filesToCopy: [(sourceURL: URL, relativePath: String, targetURL: URL)]
        if let fileFilter {
            filesToCopy = allFiles.compactMap { fileURL in
                let standardizedFileURL = fileURL.resolvingSymlinksInPath()
                let filePath = standardizedFileURL.path

                guard filePath.hasPrefix(sourcePath) else {
                    AppLog.modPack.error("File path is not within source directory: \(filePath) (source: \(sourcePath))")
                    return nil
                }

                let relativePath = String(filePath.dropFirst(sourcePath.count))
                guard fileFilter(relativePath) else {
                    return nil
                }

                let targetURL = targetDirectory.appendingPathComponent(relativePath)
                return (sourceURL: fileURL, relativePath: relativePath, targetURL: targetURL)
            }
        } else {
            filesToCopy = allFiles.compactMap { fileURL in
                let standardizedFileURL = fileURL.resolvingSymlinksInPath()
                let filePath = standardizedFileURL.path

                guard filePath.hasPrefix(sourcePath) else {
                    AppLog.modPack.error("File path is not within source directory: \(filePath) (source: \(sourcePath))")
                    return nil
                }

                let relativePath = String(filePath.dropFirst(sourcePath.count))
                let targetURL = targetDirectory.appendingPathComponent(relativePath)
                return (sourceURL: fileURL, relativePath: relativePath, targetURL: targetURL)
            }
        }

        let totalFiles = filesToCopy.count
        let filteredCount = allFiles.count - totalFiles

        if filteredCount > 0 {
            AppLog.modPack.info("Starting directory merge: \(sourceDirectory.path) -> \(targetDirectory.path), total \(totalFiles) files (filtered out \(filteredCount) files)")
        } else {
            AppLog.modPack.info("Starting directory merge: \(sourceDirectory.path) -> \(targetDirectory.path), total \(totalFiles) files")
        }

        var completed = 0
        for (sourceURL, _, targetURL) in filesToCopy {
            try Task.checkCancellation()

            let targetDir = targetURL.deletingLastPathComponent()
            try fileManager.createDirectory(
                at: targetDir,
                withIntermediateDirectories: true,
            )

            if fileManager.fileExists(atPath: targetURL.path) {
                try fileManager.removeItem(at: targetURL)
            }
            try fileManager.copyItem(at: sourceURL, to: targetURL)

            completed += 1
            onProgress?(sourceURL.lastPathComponent, completed, totalFiles)
        }

        AppLog.modPack.info("Directory merge completed: \(completed)/\(totalFiles) files")
    }

    /// Returns all regular files within a directory.
    /// - Parameter directory: The directory to scan.
    /// - Returns: An array of file URLs.
    static func getAllFiles(in directory: URL) throws -> [URL] {
        let fileManager = FileManager.default
        var files: [URL] = []

        guard let enumerator = fileManager.enumerator(
            at: directory,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants],
        ) else {
            return []
        }

        for case let fileURL as URL in enumerator {
            let resourceValues = try fileURL.resourceValues(forKeys: [.isRegularFileKey])
            if resourceValues.isRegularFile == true {
                files.append(fileURL)
            }
        }

        return files
    }

    private static func getNormalizedPath(_ path: String) -> String {
        path.hasSuffix("/") ? path : path + "/"
    }
}
