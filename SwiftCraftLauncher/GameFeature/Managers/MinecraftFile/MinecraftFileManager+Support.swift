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
