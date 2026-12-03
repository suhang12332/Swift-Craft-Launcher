//
//  LaunchCommandPreparer.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Applies authenticated player data and runtime settings to a prebuilt launch command.
struct LaunchCommandPreparer {
    func prepare(
        command: [String],
        game: GameVersionInfo,
        credentials: LaunchCredentials,
    ) -> [String] {
        var command = command
        if let agentArgument = credentials.authlibAgentArgument {
            command.insert(agentArgument, at: 0)
        }

        let replacements: [String: String] = [
            "${auth_player_name}": credentials.player.name,
            "${auth_uuid}": credentials.player.id,
            "${auth_access_token}": credentials.accessToken,
            "${auth_xuid}": credentials.player.authXuid,
        ]
        let authenticatedCommand = command.map { argument in
            replacements.reduce(into: argument) { result, pair in
                result = result.replacingOccurrences(of: pair.key, with: pair.value)
            }
        }

        return applyGameParameters(to: authenticatedCommand, game: game)
    }

    private func applyGameParameters(to command: [String], game: GameVersionInfo) -> [String] {
        let xms = game.xms > 0 ? game.xms : DIContainer.shared.ui.gameSettingsManager.globalXms
        let xmx = game.xmx > 0 ? game.xmx : DIContainer.shared.ui.gameSettingsManager.globalXmx

        let replacements: [String: String] = [
            "${xms}": "\(xms)",
            "${xmx}": "\(xmx)",
            "${game_directory}": AppPaths.profileDirectory(gameName: game.gameName).path,
        ]
        var replacedCommand = command.map { argument in
            replacements.reduce(into: argument) { result, pair in
                result = result.replacingOccurrences(of: pair.key, with: pair.value)
            }
        }

        let advancedArguments = JvmArgumentsBuilder.build(for: game)
        replacedCommand.insert(contentsOf: advancedArguments, at: 0)

        return replacedCommand
    }
}
