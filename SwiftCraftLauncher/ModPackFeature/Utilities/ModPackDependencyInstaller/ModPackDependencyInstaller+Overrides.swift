//
//  ModPackDependencyInstaller+Overrides.swift
//  ModPackFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

extension ModPackDependencyInstaller {
    /// A pre-scanned overrides directory.
    ///
    /// Scanning once lets the progress snapshot know the total file count before
    /// the first byte is copied, without walking the directory a second time.
    struct OverrideFiles: Sendable {
        let directory: URL
        let files: [URL]
    }

    /// Scans the overrides directory of an extracted modpack.
    nonisolated static func overrideFiles(extractedPath: URL) async throws -> OverrideFiles? {
        guard let overridesPath = resolveOverridesDirectory(extractedPath: extractedPath) else {
            return nil
        }

        let files = try InstanceFileCopier.getAllFiles(in: overridesPath)
        guard !files.isEmpty else { return nil }
        return OverrideFiles(directory: overridesPath, files: files)
    }

    /// Installs override files from a pre-scanned modpack directory into the game directory.
    nonisolated static func installOverrides(
        _ overrideFiles: OverrideFiles,
        resourceDir: URL,
        onProgressUpdate: (@Sendable (String, Int, Int, ModPackInstallPhase) async -> Void)?,
    ) async -> Bool {
        do {
            try await InstanceFileCopier.copyFiles(
                overrideFiles.files,
                from: overrideFiles.directory,
                to: resourceDir,
                fileFilter: nil,
            ) { fileName, completed, total in
                await onProgressUpdate?(fileName, completed, total, .overrides)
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
