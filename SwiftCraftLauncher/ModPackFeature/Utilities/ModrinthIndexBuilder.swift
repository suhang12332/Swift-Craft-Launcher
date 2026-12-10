//
//  ModrinthIndexBuilder.swift
//  ModPackFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Builds the `modrinth.index.json` structure for Modrinth modpacks.
enum ModrinthIndexBuilder {
    /// Builds a JSON string representing the Modrinth index file.
    /// - Parameters:
    ///   - gameInfo: The game version and mod loader information.
    ///   - modPackName: The display name of the modpack.
    ///   - modPackVersion: The version identifier of the modpack.
    ///   - summary: An optional description of the modpack.
    ///   - files: The list of files to include in the index.
    /// - Returns: A JSON string.
    static func build(
        gameInfo: GameVersionInfo,
        modPackName: String,
        modPackVersion: String,
        summary: String?,
        files: [ModrinthIndexFile],
    ) throws -> String {
        let gameVersion = gameInfo.gameVersion
        let loaderType = gameInfo.modLoader.lowercased()

        AppLog.modPack.info("Exporting modpack - loader type: \(loaderType), version: \(gameInfo.modVersion)")

        let dependencies = buildDependencies(
            gameVersion: gameVersion,
            loaderType: loaderType,
            loaderVersion: gameInfo.modVersion,
        )

        var jsonDict: [String: Any] = [
            "formatVersion": 1,
            "game": "minecraft",
            "versionId": modPackVersion,
            "name": modPackName,
        ]

        if let summary {
            jsonDict["summary"] = summary
        }

        var filesArray: [[String: Any]] = []
        for file in files {
            var fileDict: [String: Any] = [
                "path": file.path,
                "hashes": [
                    "sha1": file.hashes.sha1 ?? "",
                    "sha512": file.hashes.sha512 ?? "",
                ],
                "downloads": file.downloads,
                "fileSize": file.fileSize,
            ]

            if let env = file.env {
                var envDict: [String: String] = [:]
                if let client = env.client {
                    envDict["client"] = client
                }
                if let server = env.server {
                    envDict["server"] = server
                }
                if !envDict.isEmpty {
                    fileDict["env"] = envDict
                }
            }

            filesArray.append(fileDict)
        }
        jsonDict["files"] = filesArray

        var depsDict: [String: Any] = [:]
        if let minecraft = dependencies.minecraft {
            depsDict["minecraft"] = minecraft
        }
        if let forge = dependencies.forge {
            depsDict["forge"] = forge
        }
        if let fabricLoader = dependencies.fabricLoader {
            depsDict["fabric-loader"] = fabricLoader
        }
        if let quiltLoader = dependencies.quiltLoader {
            depsDict["quilt-loader"] = quiltLoader
        }
        if let neoforge = dependencies.neoforge {
            depsDict["neoforge"] = neoforge
        }
        jsonDict["dependencies"] = depsDict

        let jsonData = try JSONSerialization.data(
            withJSONObject: jsonDict,
            options: [.prettyPrinted, .sortedKeys],
        )
        return String(data: jsonData, encoding: .utf8) ?? ""
    }

    /// Builds the dependencies dictionary for the specified loader type.
    private static func buildDependencies(
        gameVersion: String,
        loaderType: String,
        loaderVersion: String?,
    ) -> ModrinthIndexDependencies {
        switch loaderType {
        case GameLoader.forge.displayName:
            return makeDependencies(minecraft: gameVersion, forge: loaderVersion)
        case GameLoader.fabric.displayName:
            return makeDependencies(minecraft: gameVersion, fabricLoader: loaderVersion)
        case GameLoader.quilt.rawValue:
            return makeDependencies(minecraft: gameVersion, quiltLoader: loaderVersion)
        case GameLoader.neoforge.displayName:
            return makeDependencies(minecraft: gameVersion, neoforge: loaderVersion)
        default:
            return makeDependencies(minecraft: gameVersion)
        }
    }

    /// Builds a dependencies payload with only the selected loader populated.
    private static func makeDependencies(
        minecraft: String,
        forgeLoader: String? = nil,
        fabricLoader: String? = nil,
        quiltLoader: String? = nil,
        neoforgeLoader: String? = nil,
        forge: String? = nil,
        fabric: String? = nil,
        quilt: String? = nil,
        neoforge: String? = nil,
        dependencies: [ModrinthIndexProjectDependency]? = nil,
    ) -> ModrinthIndexDependencies {
        ModrinthIndexDependencies(
            minecraft: minecraft,
            forgeLoader: forgeLoader,
            fabricLoader: fabricLoader,
            quiltLoader: quiltLoader,
            neoforgeLoader: neoforgeLoader,
            forge: forge,
            fabric: fabric,
            quilt: quilt,
            neoforge: neoforge,
            dependencies: dependencies,
        )
    }
}
