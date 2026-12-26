//
//  PlayerListViewModel.swift
//  PlayerFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import Observation
import SwiftUI

/// Coordinates player-list operations on top of ``PlayerStore``.
///
/// State and persistence belong to the store, so every feature observes one copy of the list.
/// This type keeps the existing call-site API — validation, error reporting, and logging —
/// and forwards reads to the store.
@MainActor
@Observable
class PlayerListViewModel {
    var players: [Player] { store.players }
    var currentPlayer: Player? { store.currentPlayer }

    private var store: PlayerStore { DIContainer.shared.ui.playerStore }

    @ObservationIgnored private var hasLoadedPlayers = false

    /// Loads the player list on first invocation; subsequent calls are ignored.
    func loadPlayersIfNeeded() async {
        guard !hasLoadedPlayers else { return }
        await loadPlayersSafely()
    }

    /// Loads the player list, throwing on failure.
    ///
    /// - Throws: A `GlobalError` if loading fails.
    func loadPlayersThrowing() async throws {
        try await store.reload()

        let count = players.count
        let playerName = currentPlayer?.name ?? "none"
        AppLog.player.debug("Player list loaded, count: \(count)")
        AppLog.player.debug("Current player (after loading): \(playerName)")
    }

    private func loadPlayersSafely() async {
        do {
            try await loadPlayersThrowing()
            hasLoadedPlayers = true
        } catch {
            let globalError = GlobalError.from(error)
            AppLog.player.error("Failed to load player list: \(globalError.localizedDescription)")
            DIContainer.shared.core.errorHandler.handle(globalError)
        }
    }

    /// Runs a throwing operation, reporting any failure through the shared error handler.
    private func performReportingFailure(operation: String, _ action: () async throws -> Void) async -> Bool {
        do {
            try await action()
            return true
        } catch {
            let globalError = GlobalError.from(error)
            AppLog.player.error("Failed to \(operation): \(globalError.localizedDescription)")
            DIContainer.shared.core.errorHandler.handle(globalError)
            return false
        }
    }

    /// Adds an offline player with the given name, throwing on failure.
    ///
    /// - Parameter name: The player's display name.
    /// - Throws: A `GlobalError` if adding the player fails.
    func addPlayerThrowing(name: String) async throws {
        try await store.addPlayer(name: name, isOnline: false, avatarName: "")
        let playerName = currentPlayer?.name ?? "none"
        AppLog.player.debug("Current player (after adding): \(playerName)")
    }

    /// Adds an offline player with the given name.
    ///
    /// - Parameter name: The player's display name.
    /// - Returns: `true` if the player was added successfully.
    func addPlayer(name: String) async -> Bool {
        await performReportingFailure(operation: "add player") {
            try await self.addPlayerThrowing(name: name)
        }
    }

    /// Adds an online (Minecraft) player from a profile response, throwing on failure.
    ///
    /// - Parameter profile: The Minecraft profile response.
    /// - Throws: A `GlobalError` if adding the player fails.
    func addOnlinePlayerThrowing(profile: MinecraftProfileResponse) async throws {
        let avatarUrl =
            profile.skins.isEmpty ? "" : profile.skins[0].url.httpToHttps()
        try await store.addPlayer(
            name: profile.name,
            uuid: profile.id,
            isOnline: true,
            avatarName: avatarUrl,
            accToken: profile.accessToken,
            refreshToken: profile.refreshToken,
            xuid: profile.authXuid,
        )
        let playerName = currentPlayer?.name ?? "none"
        AppLog.player.debug("Current player (after adding): \(playerName)")
    }

    /// Adds an online (Minecraft) player from a profile response.
    ///
    /// - Parameter profile: The Minecraft profile response.
    /// - Returns: `true` if the player was added successfully.
    func addOnlinePlayer(profile: MinecraftProfileResponse) async -> Bool {
        await performReportingFailure(operation: "add online player") {
            try await self.addOnlinePlayerThrowing(profile: profile)
        }
    }

    /// Adds a Yggdrasil-authenticated player from a profile, throwing on failure.
    ///
    /// - Parameter profile: The Yggdrasil player profile.
    /// - Throws: A `GlobalError` if adding the player fails.
    func addOnlinePlayerThrowing(profile: YggdrasilProfile) async throws {
        let avatarUrl = profile.skins.isEmpty ? "" : profile.skins[0].url.httpToHttps()
        try await store.addPlayer(
            name: profile.name,
            uuid: profile.id,
            isOnline: false,
            avatarName: avatarUrl,
            accToken: profile.accessToken,
            refreshToken: profile.refreshToken,
            xuid: "",
        )
    }

    /// Adds a Yggdrasil-authenticated player from a profile.
    ///
    /// - Parameter profile: The Yggdrasil player profile.
    /// - Returns: `true` if the player was added successfully.
    func addOnlinePlayer(profile: YggdrasilProfile) async -> Bool {
        await performReportingFailure(operation: "add Yggdrasil player") {
            try await self.addOnlinePlayerThrowing(profile: profile)
        }
    }

    /// Deletes a player by identifier, throwing on failure.
    ///
    /// - Parameter id: The identifier of the player to delete.
    /// - Throws: A `GlobalError` if deletion fails.
    func deletePlayerThrowing(byID id: String) async throws {
        try await store.deletePlayer(byID: id)
    }

    /// Deletes a player by identifier.
    ///
    /// - Parameter id: The identifier of the player to delete.
    /// - Returns: `true` if the player was deleted successfully.
    func deletePlayer(byID id: String) async -> Bool {
        await performReportingFailure(operation: "delete player") {
            try await self.deletePlayerThrowing(byID: id)
        }
    }

    /// Sets the current player by identifier, throwing on failure.
    ///
    /// - Parameter playerId: The identifier of the player to set as current.
    /// - Throws: A `GlobalError` if the player is not found.
    func setCurrentPlayerThrowing(byID playerId: String) async throws {
        try await store.select(id: playerId)

        let playerName = currentPlayer?.name ?? "unknown"
        AppLog.player.debug(
            "Set player (ID: \(playerId), name: \(playerName)) as current player, data saved.",
        )
    }

    /// Sets the current player by identifier.
    ///
    /// - Parameter playerId: The identifier of the player to set as current.
    func setCurrentPlayer(byID playerId: String) async {
        if playerId != currentPlayer?.id {
            do {
                try await setCurrentPlayerThrowing(byID: playerId)
            } catch {
                let globalError = GlobalError.from(error)
                AppLog.player.error("Failed to set current player: \(globalError.localizedDescription)")
                DIContainer.shared.core.errorHandler.handle(globalError)
            }
        }
    }

    /// Checks whether a player with the given name already exists.
    ///
    /// - Parameter name: The name to check.
    /// - Returns: `true` if a matching player exists.
    func playerExists(name: String) async -> Bool {
        (try? await DIContainer.shared.ui.playerDataManager.playerExistsThrowing(name: name)) ?? false
    }
}
