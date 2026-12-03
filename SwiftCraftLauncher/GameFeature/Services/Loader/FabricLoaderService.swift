//
//  FabricLoaderService.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Fetches and manages Fabric mod loader versions and profiles.
enum FabricLoaderService {
    static let config = FabricLikeLoaderService.Config(
        gameLoader: .fabric,
        labelName: GameLoader.fabric.labelName,
        missingVersionErrorKey: "error.validation.fabric_loader_version_missing",
    )

    static func setupWithSpecificVersionThrowing(
        for gameVersion: String,
        loaderVersion: String,
        gameInfo: GameVersionInfo,
        onProgressUpdate: @escaping @Sendable (String, Int, Int) -> Void,
    ) async throws -> ModLoaderSetupResult {
        try await FabricLikeLoaderService.setupWithSpecificVersionThrowing(
            config: config,
            for: gameVersion,
            loaderVersion: loaderVersion,
            gameInfo: gameInfo,
            onProgressUpdate: onProgressUpdate,
        )
    }
}

extension FabricLoaderService: ModLoaderHandler { }
