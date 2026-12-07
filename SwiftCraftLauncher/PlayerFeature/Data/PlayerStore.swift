//
//  PlayerStore.swift
//  PlayerFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import Observation

/// The single in-memory source of truth for the player list.
///
/// Every mutation is one transaction: persist through ``PlayerDataManager`` first, then commit
/// the changed value to `players`. A failed save therefore never leaves the UI showing state
/// that is not on disk, and no caller has to remember to announce the change — views observe
/// this object and re-render on commit.
@MainActor
@Observable
final class PlayerStore {
    private(set) var players: [Player] = []

    /// Derived from `players` so the two can never disagree about who is current.
    var currentPlayer: Player? { players.first { $0.isCurrent } }

    private let persistence = DIContainer.shared.ui.playerDataManager

    /// `nonisolated` so the container can build the store at its declaration site; every read
    /// and write of `players` still happens on the main actor.
    nonisolated init() { }

    /// Reloads the list from disk, promoting the first player when none is marked current.
    ///
    /// - Throws: A `GlobalError` if loading fails, or if the promotion cannot be persisted.
    func reload() throws {
        var loaded = try persistence.loadPlayersThrowing()

        guard loaded.contains(where: { $0.isCurrent }) else {
            guard !loaded.isEmpty else {
                commit([])
                return
            }

            loaded[0].isCurrent = true
            try persistence.saveProfilesThrowing(loaded)
            commit(loaded)
            AppLog.player.debug("No current player found, selected first player: \(loaded[0].name)")
            return
        }

        commit(loaded)
    }

    /// Persists `player`, then replaces its in-memory copy.
    ///
    /// - Parameter player: The updated player, matched to the list by `id`.
    /// - Throws: A `GlobalError` if the write fails; the in-memory list stays untouched.
    func update(_ player: Player) throws {
        try persistence.updatePlayer(player)

        guard let index = players.firstIndex(where: { $0.id == player.id }) else {
            AppLog.player.debug("Persisted update for player not in the store: \(player.id)")
            return
        }

        var next = players
        next[index] = player
        commit(next)
        AppLog.player.debug("Player updated in store: \(player.name)")
    }

    /// Marks `id` as the current player and persists the selection.
    ///
    /// - Parameter id: The identifier of the player to select.
    /// - Throws: A `GlobalError` if the player is unknown or the selection cannot be persisted.
    func select(id: String) throws {
        guard let index = players.firstIndex(where: { $0.id == id }) else {
            throw GlobalError.player(
                i18nKey: "error.player.not_found",
                level: .notification,
                message: "Player with ID \"\(id)\" not found in player list",
            )
        }

        var next = players
        for i in next.indices {
            next[i].isCurrent = (i == index)
        }

        try persistence.saveProfilesThrowing(next)

        commit(next)
    }

    /// The player with the given identifier, if it is currently loaded.
    ///
    /// - Parameter id: The identifier to look up.
    /// - Returns: The matching player, or `nil` when it is not in the loaded list.
    func player(id: String) -> Player? {
        players.first { $0.id == id }
    }

    private func commit(_ players: [Player]) {
        self.players = players
    }
}
