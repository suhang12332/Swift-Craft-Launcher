//
//  ForgeLikeLoaderService.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Shared implementation for Forge-family mod loaders (Forge and NeoForge).
enum ForgeLikeLoaderService {
    static func setupWithSpecificVersionThrowing(
        config: ModLoaderServiceConfig,
        for gameVersion: String,
        loaderVersion: String,
        gameInfo: GameVersionInfo,
        onProgressUpdate: @escaping @Sendable (String, Int, Int) -> Void,
    ) async throws -> ModLoaderSetupResult {
        AppLog.game.info("Starting to set specified \(config.labelName) loader version: \(loaderVersion)")

        let profile = try await config.fetchProfile(for: gameVersion, loaderVersion: loaderVersion)
        let librariesDirectory = AppPaths.librariesDirectory
        let fileManager = CommonFileManager()

        let totalDownloads = profile.libraries.count {
            $0.downloadable
        }
        let totalProcessors = (profile.processors ?? []).count {
            ($0.sides ?? [AppConstants.EnvironmentTypes.client]).contains(AppConstants.EnvironmentTypes.client)
        }
        let totalTasks = totalDownloads + totalProcessors

        fileManager.onProgressUpdate = { name, completed, _ in onProgressUpdate(name, completed, totalTasks) }

        try await fileManager.downloadLoaderJarsThrowing(
            libraries: profile.libraries,
            loaderName: config.labelName,
        )

        if let processors = profile.processors, totalProcessors > 0 {
            try await fileManager.executeProcessors(
                processors: processors,
                librariesDir: librariesDirectory,
                gameVersion: gameVersion,
                javaPath: gameInfo.javaPath,
                data: profile.data,
                gameName: gameInfo.gameName,
            ) { message, current, _ in
                onProgressUpdate(message, totalDownloads + current, totalTasks)
            }
        }

        return try ModLoaderSetupResult(
            profile: profile,
            librariesDirectory: librariesDirectory,
            config: config,
            gameVersion: gameVersion,
            loaderVersion: loaderVersion,
            jvmArguments: (profile.arguments.jvm ?? []).map {
                $0.replacingJVMPlaceholders(gameVersion: gameVersion)
            },
        )
    }
}
