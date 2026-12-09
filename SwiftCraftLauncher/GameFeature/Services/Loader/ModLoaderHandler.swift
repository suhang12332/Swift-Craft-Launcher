//
//  ModLoaderHandler.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// The launch configuration produced when a mod loader is set up for an instance.
struct ModLoaderSetupResult {
    let loaderVersion: String
    let classpath: String
    let mainClass: String
    let gameArguments: [String]
    let jvmArguments: [String]
}

extension ModLoaderSetupResult {
    /// Builds the launch configuration from a downloaded loader profile.
    ///
    /// - Throws: A `GlobalError` when the profile does not pin a loader version.
    init(
        profile: ModrinthLoader,
        librariesDirectory: URL,
        config: ModLoaderServiceConfig,
        gameVersion: String,
        loaderVersion: String,
        jvmArguments: [String],
    ) throws {
        guard let version = profile.version else {
            throw GlobalError.installation(
                i18nKey: config.missingVersionErrorKey,
                level: .notification,
                message: "\(config.labelName) profile missing version for game \(gameVersion), loaderVersion \(loaderVersion)",
            )
        }

        self.init(
            loaderVersion: version,
            classpath: CommonService.generateClasspath(from: profile, librariesDir: librariesDirectory),
            mainClass: profile.mainClass,
            gameArguments: profile.arguments.game ?? [],
            jvmArguments: jvmArguments,
        )
    }
}

/// Configuration shared by the loader-family service implementations.
struct ModLoaderServiceConfig {
    let gameLoader: GameLoader
    let labelName: String
    let missingVersionErrorKey: String

    /// Fetches the loader profile for the given game and loader versions.
    func fetchProfile(
        for minecraftVersion: String,
        loaderVersion: String,
    ) async throws -> ModrinthLoader {
        let namespace = "\(gameLoader.displayName)-\(minecraftVersion)-\(loaderVersion)"

        return try await CommonService.fetchLoaderProfile(
            loaderId: gameLoader.modrinthLoaderId,
            loaderVersion: loaderVersion,
            namespace: namespace,
            gameVersion: minecraftVersion,
        )
    }
}

/// Defines the common interface for mod loader setup operations.
protocol ModLoaderHandler {
    static func setupWithSpecificVersionThrowing(
        for gameVersion: String,
        loaderVersion: String,
        gameInfo: GameVersionInfo,
        onProgressUpdate: @escaping @Sendable (String, Int, Int) -> Void,
    ) async throws -> ModLoaderSetupResult
}
