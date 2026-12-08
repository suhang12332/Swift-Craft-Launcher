//
//  ModPackDependencyInstaller+Overrides.swift
//  ModPackFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

extension ModPackDependencyInstaller {
    /// Installs override files from the extracted modpack into the game directory.
    ///
    /// The overrides directory is scanned once; `onTotal` receives the file count
    /// before copying starts so progress can be reported without another walk.
    static func installOverrides(
        extractedPath: URL,
        resourceDir: URL,
        onTotal: (@MainActor (Int) -> Void)? = nil,
        onProgressUpdate: (@Sendable (String, Int, Int, DownloadType) -> Void)?,
    ) async -> Bool {
        guard let overridesPath = resolveOverridesDirectory(extractedPath: extractedPath) else {
            return true
        }

        do {
            let allFiles = try InstanceFileCopier.getAllFiles(in: overridesPath)
            let totalFiles = allFiles.count

            guard totalFiles > 0 else {
                return true
            }

            await onTotal?(totalFiles)

            try await InstanceFileCopier.copyFiles(
                allFiles,
                from: overridesPath,
                to: resourceDir,
                fileFilter: nil,
            ) { fileName, completed, total in
                onProgressUpdate?(fileName, completed, total, .overrides)
            }

            return true
        } catch {
            AppLog.modPack.error("Failed to process overrides folder: \(error.localizedDescription)")
            return false
        }
    }

    /// Locates the overrides directory inside an extracted modpack.
    ///
    /// Some pack formats use differently-cased or nested directory names.
    private static func resolveOverridesDirectory(extractedPath: URL) -> URL? {
        let overridesPath = extractedPath.appendingPathComponent("overrides")
        if FileManager.default.fileExists(atPath: overridesPath.path) {
            return overridesPath
        }

        let possiblePaths = ["overrides", "Override", "override", "minecraft"]
        for pathName in possiblePaths {
            let testPath = extractedPath.appendingPathComponent(pathName)
            if FileManager.default.fileExists(atPath: testPath.path) {
                return testPath
            }
        }

        return nil
    }
}
