//
//  MinecraftFileManager+Support.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Support types and helpers for MinecraftFileManager.
enum MinecraftFileManagerConstants {
    static let metaSubdirectories: [URL] = [
        AppPaths.versionsDirectory,
        AppPaths.librariesDirectory,
        AppPaths.nativesDirectory,
        AppPaths.assetsDirectory,
        AppPaths.indexesDirectory,
        AppPaths.objectsDirectory,
    ]
    static let assetChunkSize = 500
}

extension MinecraftFileManager {
    /// The core files and resolved library downloads for one installation.
    struct CoreDownloadPlan: Sendable {
        struct LibraryDownload: Sendable {
            let library: Library
            let native: NativeDownload?
        }

        struct NativeDownload: Sendable {
            let classifier: String
            let artifact: LibraryArtifact
        }

        let manifest: MinecraftVersionManifest
        let libraries: [LibraryDownload]
        let totalFiles: Int

        init(manifest: MinecraftVersionManifest) {
            self.manifest = manifest

            let supportedPlatforms = MacRuleEvaluator.getSupportedMacOSIdentifiers(minecraftVersion: manifest.id)
            libraries = Self.applicableLibraries(in: manifest).map { library in
                LibraryDownload(
                    library: library,
                    native: Self.nativeDownload(for: library, supportedPlatforms: supportedPlatforms),
                )
            }

            // Count the client and logging config, one step per library (including
            // native-only entries), and one extra step per matched native artifact.
            totalFiles = 2 + libraries.count + libraries.count { $0.native != nil }
        }

        /// launcher-meta repeats some entries per architecture (e.g. text2speech
        /// on 1.12.2); keep one per Maven coordinate to avoid writing the same file concurrently.
        private static func applicableLibraries(in manifest: MinecraftVersionManifest) -> [Library] {
            var libraries: [Library] = []
            var indexByName: [String: Int] = [:]

            for library in manifest.libraries where LibraryFilter.shouldDownloadLibrary(library, minecraftVersion: manifest.id) {
                if let index = indexByName[library.name] {
                    // Prefer the entry that declares native classifiers.
                    if libraries[index].natives == nil, library.natives != nil {
                        libraries[index] = library
                    }
                    continue
                }
                indexByName[library.name] = libraries.count
                libraries.append(library)
            }

            return libraries
        }

        private static func nativeDownload(for library: Library, supportedPlatforms: [String]) -> NativeDownload? {
            guard let classifiers = library.downloads.classifiers,
                  let natives = library.natives,
                  let match = natives.first(where: { supportedPlatforms.contains($0.key) }),
                  let artifact = classifiers[match.value] else {
                return nil
            }

            return NativeDownload(classifier: match.value, artifact: artifact)
        }
    }
}
