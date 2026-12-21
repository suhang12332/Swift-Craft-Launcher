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
    /// `overrides` is applied first, then `client-overrides` on top of it.
    /// `server-overrides` is skipped because this launcher only installs clients.
    ///
    /// The override directories are scanned once; `onTotal` receives the combined
    /// file count before copying starts so progress can be reported without another walk.
    static func installOverrides(
        extractedPath: URL,
        resourceDir: URL,
        onTotal: (@MainActor (Int) -> Void)? = nil,
        onProgressUpdate: (@Sendable (String, Int, Int, DownloadType) -> Void)?,
    ) async -> Bool {
        let overridesPaths = resolveOverridesDirectories(extractedPath: extractedPath)
        guard !overridesPaths.isEmpty else {
            return true
        }

        do {
            let layers = try overridesPaths.map { path in
                (path: path, files: try InstanceFileCopier.getAllFiles(in: path))
            }
            let totalFiles = layers.reduce(0) { $0 + $1.files.count }

            guard totalFiles > 0 else {
                return true
            }

            await onTotal?(totalFiles)

            var completedFiles = 0
            for layer in layers {
                try InstanceFileCopier.copyFiles(
                    layer.files,
                    from: layer.path,
                    to: resourceDir,
                    fileFilter: nil,
                ) { fileName, completed, _ in
                    onProgressUpdate?(fileName, completedFiles + completed, totalFiles, .overrides)
                }
                completedFiles += layer.files.count
            }

            return true
        } catch {
            AppLog.modPack.error("Failed to process overrides folder: \(error.localizedDescription)")
            return false
        }
    }

    /// Locates the override directories inside an extracted modpack, in application order.
    ///
    /// `minecraft` covers MultiMC / Prism packs, whose game files live in that subdirectory.
    private static func resolveOverridesDirectories(extractedPath: URL) -> [URL] {
        var paths: [URL] = []

        let possiblePaths = ["overrides", "minecraft"]
        for pathName in possiblePaths {
            let testPath = extractedPath.appendingPathComponent(pathName)
            if FileManager.default.fileExists(atPath: testPath.path) {
                paths.append(testPath)
                break
            }
        }

        let clientOverridesPath = extractedPath.appendingPathComponent("client-overrides")
        if FileManager.default.fileExists(atPath: clientOverridesPath.path) {
            paths.append(clientOverridesPath)
        }

        return paths
    }
}
