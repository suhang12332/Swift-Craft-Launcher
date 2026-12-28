//
//  PlayerDataManager.swift
//  PlayerFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Coordinates player data across ``UserProfileStore`` and ``AuthCredentialStore``.
///
/// Profiles are persisted to `UserDefaults` (plist) and credentials are stored in the system Keychain.
/// Runs off the main actor so Keychain and UserDefaults I/O never blocks the UI.
actor PlayerDataManager {
    private let profileStore: UserProfileStore
    private let credentialStore = AuthCredentialStore()

    init() {
        profileStore = UserProfileStore()
    }

    /// Adds a new player with the specified properties.
    ///
    /// - Parameters:
    ///   - name: The player's display name.
    ///   - uuid: A unique identifier. An offline UUID is generated when this is `nil`.
    ///   - isOnline: Whether the account uses Microsoft authentication and should persist its Keychain credential.
    ///   - avatarName: The avatar image name or URL.
    ///   - accToken: The access token for online authentication.
    ///   - refreshToken: The refresh token for online authentication.
    ///   - xuid: The Xbox user identifier.
    /// - Throws: A `GlobalError` if the player already exists or creation fails.
    func addPlayer(
        name: String,
        uuid: String? = nil,
        isOnline: Bool,
        avatarName: String,
        accToken: String = "",
        refreshToken: String = "",
        xuid: String = "",
    ) async throws {
        if try await playerExistsThrowing(name: name) {
            throw GlobalError.player(
                i18nKey: "error.player.already_exists",
                level: .notification,
                message: "Player with name \"\(name)\" already exists",
            )
        }

        do {
            let credential: AuthCredential?
            if isOnline, !accToken.isEmpty {
                let tempId: String
                if let providedUUID = uuid {
                    tempId = providedUUID
                } else {
                    tempId = try PlayerUtils.generateOfflineUUID(for: name)
                }
                credential = AuthCredential(
                    userId: tempId,
                    accessToken: accToken,
                    refreshToken: refreshToken,
                    xuid: xuid,
                )
            } else {
                credential = nil
            }

            let newPlayer = try Player(
                name: name,
                uuid: uuid,
                avatar: avatarName.isEmpty ? nil : avatarName,
                credential: credential,
            )

            try profileStore.addProfile(newPlayer.profile)

            if let credential = newPlayer.credential {
                if !credentialStore.saveCredential(credential) {
                    try? profileStore.deleteProfile(byID: newPlayer.id)
                    throw GlobalError.validation(
                        i18nKey: "error.validation.credential_save_failed",
                        level: .notification,
                        message: "Failed to save credential to Keychain for player \"\(name)\" (ID: \(newPlayer.id))",
                    )
                }
            }

            AppLog.player.debug("New player added: \(name)")
        } catch {
            throw GlobalError.player(
                i18nKey: "error.player.creation_failed",
                level: .notification,
                message: "Failed to create player \"\(name)\": \(error.localizedDescription)",
            )
        }
    }

    /// Loads all saved players, throwing on failure.
    ///
    /// - Returns: An array of players.
    /// - Throws: A `GlobalError` if loading fails.
    func loadPlayersThrowing() async throws -> [Player] {
        await OfflineUserServerMap.loadIfNeeded()
        let profiles = try profileStore.loadProfilesThrowing()

        return profiles.map { profile in
            Player(profile: profile, credential: nil)
        }
    }

    /// Loads the authentication credential for the specified player.
    ///
    /// - Parameter userId: The player's identifier.
    /// - Returns: The credential, or `nil` if none exists.
    func loadCredential(userId: String) -> AuthCredential? {
        credentialStore.loadCredential(userId: userId)
    }

    /// Returns a copy of `player` with its Keychain credential filled in when it is missing.
    ///
    /// - Parameter player: The player whose credential should be resolved.
    /// - Returns: The player with a credential when one is stored, otherwise the original value.
    func playerWithCredentialLoaded(_ player: Player) -> Player {
        guard player.credential == nil else { return player }

        var copy = player
        copy.credential = loadCredential(userId: player.id)
        return copy
    }

    /// Checks whether a player with the given name already exists (case-insensitive).
    ///
    /// - Parameter name: The name to check.
    /// - Returns: `true` if a matching player exists.
    /// - Throws: A `GlobalError` if the player list cannot be loaded.
    func playerExistsThrowing(name: String) async throws -> Bool {
        let players = try await loadPlayersThrowing()
        return players.contains { $0.name.lowercased() == name.lowercased() }
    }

    /// Deletes a player by identifier, including their credential and server mappings.
    ///
    /// The current-player selection is reconciled by ``PlayerStore`` after this layer
    /// commits the deletion.
    ///
    /// - Parameter id: The identifier of the player to delete.
    /// - Throws: A `GlobalError` if the player cannot be found or deletion fails.
    func deletePlayer(byID id: String) async throws {
        try profileStore.deleteProfile(byID: id)
        _ = credentialStore.deleteCredential(userId: id)
        await OfflineUserServerMap.removeServer(for: id)

        AppLog.player.debug("Player deleted (ID: \(id))")
    }

    /// Persists only the profiles, leaving Keychain credentials untouched.
    ///
    /// Use this when a change touches profile fields alone — switching the current player,
    /// for example — so credentials are not rewritten on every such change.
    ///
    /// - Parameter players: The players whose profiles should be written.
    /// - Throws: A `GlobalError` if the profiles cannot be encoded.
    func saveProfilesThrowing(_ players: [Player]) throws {
        try profileStore.saveProfilesThrowing(players.map(\.profile))
    }

    /// Persists an existing player's profile and credential.
    ///
    /// This layer only touches disk; the in-memory list is committed by ``PlayerStore`` after
    /// this call returns, so a failure leaves observers on the previous value.
    ///
    /// - Parameter updatedPlayer: The player with updated values.
    /// - Throws: A `GlobalError` if the update fails.
    func updatePlayer(_ updatedPlayer: Player) throws {
        try profileStore.updateProfile(updatedPlayer.profile)

        if let credential = updatedPlayer.credential {
            if !credentialStore.saveCredential(credential) {
                throw GlobalError.validation(
                    i18nKey: "error.validation.credential_update_failed",
                    level: .notification,
                    message: "Failed to save updated credential to Keychain for player \"\(updatedPlayer.name)\" (ID: \(updatedPlayer.id))",
                )
            }
        } else {
            AppLog.player.debug("No new credentials provided, keeping existing Keychain state - userId: \(updatedPlayer.id)")
        }

        AppLog.player.debug("Player info updated: \(updatedPlayer.name)")
    }
}
