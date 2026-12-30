//
//  GlobalResourceFilter.swift
//  ResourceFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Discarded with the global install sheet's game list.
struct GlobalInstallOptions {
    var games: [GameVersionInfo] = []
    var modHashes: [String: Set<String>] = [:]
    var isEmpty: Bool { games.isEmpty }
}

/// Filters compatible games for a resource by checking version support and installation state.
/// - Parameters:
///   - detail: The project detail containing supported versions and loaders.
///   - gameRepository: The game repository for local game data.
///   - resourceType: The type of resource.
///   - projectId: The project identifier.
/// - Returns: The game versions compatible with and not already containing the resource.
@MainActor
func filterCompatibleGames(
    detail: ModrinthProjectDetail,
    gameRepository: GameRepository,
    resourceType: String,
    projectId: String,
) async -> GlobalInstallOptions {
    let supportedVersions = Set(detail.gameVersions)
    let supportedLoaders = Set(detail.loaders.map { $0.lowercased() })
    let resourceTypeLowercased = resourceType.lowercased()

    // Filter locally compatible games by version and loader support.
    let compatibleGames = gameRepository.games.compactMap { game -> GameVersionInfo? in
        if VersionFilter.allowsCrossVersionInstall(for: resourceTypeLowercased) {
            return game
        }
        let localLoader = game.modLoader.lowercased()
        let match: Bool = {
            switch (resourceTypeLowercased, localLoader) {
            case (ResourceType.datapack.rawValue, _) where game.isVanilla:
                return supportedVersions.contains(game.gameVersion)
                    && supportedLoaders.contains(ResourceType.datapack.rawValue)
            case (ResourceType.shader.rawValue, _) where !game.isVanilla:
                return supportedVersions.contains(game.gameVersion)
            case (ResourceType.resourcepack.rawValue, _) where game.isVanilla:
                return supportedVersions.contains(game.gameVersion)
                    && supportedLoaders.contains(GameLoader.modrinthVanillaLoaderId)
            case (ResourceType.resourcepack.rawValue, _),
                 (ResourceType.minecraftJavaServer.rawValue, _):
                return supportedVersions.contains(game.gameVersion)
            default:
                return supportedVersions.contains(game.gameVersion)
                    && supportedLoaders.contains(localLoader)
            }
        }()
        return match ? game : nil
    }

    // Check installation state using hashes from all compatible versions.
    return await withTaskGroup(of: (GameVersionInfo, Set<String>?)?.self) { group in
        for game in compatibleGames {
            group.addTask {
                // Determine the resource installation directory for this game.
                let resourceDir =
                    AppPaths.resourceDirectory(for: resourceType, gameName: game.gameName)
                    ?? AppPaths.modsDirectory(gameName: game.gameName)

                // Check whether the resource is already installed using hash matching.
                let installation = await ModrinthService.checkProjectInstallation(
                    projectId: projectId,
                    selectedVersions: [game.gameVersion],
                    selectedLoaders: [game.modLoader],
                    type: resourceType,
                    modsDir: resourceDir,
                )

                guard !installation.isInstalled else { return nil }
                return (game, resourceTypeLowercased == ResourceType.mod.rawValue ? installation.hashes : nil)
            }
        }

        var results = GlobalInstallOptions()
        for await case let (game, hashes)? in group {
            results.games.append(game)
            results.modHashes[game.id] = hashes
        }
        return results
    }
}
