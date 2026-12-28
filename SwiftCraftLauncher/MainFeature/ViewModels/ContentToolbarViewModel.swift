//
//  ContentToolbarViewModel.swift
//  MainFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import SwiftUI

/// Provides preloaded skin and profile data for the content toolbar's skin manager.
@MainActor
@Observable
final class ContentToolbarViewModel {
    var isLoadingSkin: Bool = false
    var preloadedSkinInfo: PlayerSkinService.PublicSkinInfo?
    var preloadedProfile: MinecraftProfileResponse?

    init() { }

    /// Preloads skin and profile data for the given player before opening the skin manager.
    ///
    /// For Microsoft accounts the method validates and refreshes the player token before fetching.
    /// - Parameter player: The player whose skin data should be loaded, or `nil` to skip.
    func preloadSkinDataForManager(player: Player?) async {
        guard let player else { return }

        isLoadingSkin = true
        defer { isLoadingSkin = false }

        if !player.isMicrosoftAccount {
            await loadPreloadedData(for: player)
            return
        }

        AppLog.main.info("Validating token for player \(player.name) before opening skin manager")

        let playerWithCredential = await DIContainer.shared.ui.playerDataManager
            .playerWithCredentialLoaded(player)

        let validatedPlayer: Player
        do {
            validatedPlayer = try await DIContainer.shared.system.minecraftAuthService.validateAndRefreshPlayerTokenThrowing(for: playerWithCredential)

            if validatedPlayer.authAccessToken != player.authAccessToken {
                AppLog.main.info("Token updated for player \(player.name), saving to data manager")
                do {
                    try await DIContainer.shared.ui.playerStore.update(validatedPlayer)
                    AppLog.main.debug("Token info updated in player data manager")
                } catch {
                    AppLog.main.error("Failed to save updated token: \(error.localizedDescription)")
                    DIContainer.shared.core.errorHandler.handle(error)
                }
            }
        } catch {
            AppLog.main.error("Failed to refresh token: \(error.localizedDescription)")
            validatedPlayer = playerWithCredential
        }

        await loadPreloadedData(for: validatedPlayer)
    }

    /// Clears any previously preloaded skin and profile data.
    func clearPreloadedSkinData() {
        preloadedSkinInfo = nil
        preloadedProfile = nil
    }

    /// Loads the profile once and derives skin info from it.
    private func loadPreloadedData(for player: Player) async {
        let profile = await fetchPlayerProfileSafely(player: player)
        preloadedProfile = profile
        preloadedSkinInfo = profile.flatMap { PlayerSkinService.publicSkinInfo(from: $0) }
    }

    private func fetchPlayerProfileSafely(player: Player) async -> MinecraftProfileResponse? {
        do {
            return try await PlayerSkinService.fetchPlayerProfileThrowing(player: player)
        } catch {
            let globalError = GlobalError.from(error)
            AppLog.player.error("Fetch player profile failed: \(globalError.localizedDescription)")
            DIContainer.shared.core.errorHandler.handle(globalError)
            return nil
        }
    }
}
