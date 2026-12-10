//
//  FabricLikeLoaderService.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Shared implementation for Fabric-family mod loaders (Fabric and Quilt).
enum FabricLikeLoaderService {
    static func setupWithSpecificVersionThrowing(
        config: ModLoaderServiceConfig,
        for gameVersion: String,
        loaderVersion: String,
        gameInfo _: GameVersionInfo,
        onProgressUpdate: @escaping @Sendable (String, Int, Int) -> Void,
    ) async throws -> ModLoaderSetupResult {
        AppLog.game.info("Starting to set specified \(config.labelName) loader version: \(loaderVersion)")

        let profile = try await config.fetchProfile(for: gameVersion, loaderVersion: loaderVersion)
        let librariesDirectory = AppPaths.librariesDirectory
        let fileManager = CommonFileManager()
        fileManager.onProgressUpdate = onProgressUpdate

        try await fileManager.downloadLoaderJarsThrowing(
            libraries: profile.libraries,
            loaderName: config.labelName,
        )

        return try ModLoaderSetupResult(
            profile: profile,
            librariesDirectory: librariesDirectory,
            config: config,
            gameVersion: gameVersion,
            loaderVersion: loaderVersion,
            jvmArguments: profile.arguments.jvm ?? [],
        )
    }
}
