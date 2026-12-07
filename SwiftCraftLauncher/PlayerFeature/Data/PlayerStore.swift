//
//  PlayerStore.swift
//  PlayerFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import Observation

/// The single in-memory copy of the player list.
///
/// Views observe this object instead of a per-view-model copy, so an update applied here is
/// visible to every reader at once. Persistence stays with ``PlayerDataManager``: `reload()`
/// and `select(id:)` go through it, while `apply(_:)` accepts a player that an external writer
/// has already persisted.
@MainActor
@Observable
final class PlayerStore {
    private(set) var players: [Player] = []
    private(set) var currentPlayer: Player?

    private let persistence = DIContainer.shared.ui.playerDataManager

    /// `nonisolated` so the container can build the store at its declaration site; every read
    /// and write of `players` still happens on the main actor.
    nonisolated init() { }

    /// Reloads the list from disk, promoting the first player when none is marked current.
    ///
    /// - Throws: A `GlobalError` if loading fails, or if the promotion cannot be persisted.
    func reload() throws {
        var loaded = try persistence.loadPlayersThrowing()

        guard let current = loaded.first(where: { $0.isCurrent }) else {
            guard !loaded.isEmpty else {
                commit([], current: nil)
                return
            }

            loaded[0].isCurrent = true
            try persistence.savePlayersThrowing(loaded)
            commit(loaded, current: loaded[0])
            AppLog.player.debug("No current player found, selected first player: \(loaded[0].name)")
            return
        }

        commit(loaded, current: current)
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

        try persistence.savePlayersThrowing(next)

        commit(next, current: next[index])
    }

    /// Replaces the in-memory copy of an already persisted player.
    ///
    /// - Parameter player: The updated player, matched to the list by `id`.
    func apply(_ player: Player) {
        guard let index = players.firstIndex(where: { $0.id == player.id }) else { return }

        var next = players
        next[index] = player
        commit(next, current: currentPlayer?.id == player.id ? player : currentPlayer)
    }

    private func commit(_ players: [Player], current: Player?) {
        self.players = players
        currentPlayer = current
    }
}
