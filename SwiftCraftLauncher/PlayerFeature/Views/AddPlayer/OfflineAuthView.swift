//
//  OfflineAuthView.swift
//  PlayerFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// Displays the offline account creation flow, allowing the user to input a custom player name.
struct OfflineAuthView: View {
    @Environment(PlayerListViewModel.self)
    private var playerListViewModel

    @Binding var playerName: String
    @Binding var isPlayerNameValid: Bool

    @State private var showErrorPopover: Bool = false
    @State private var playerNameError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            playerInfoSection
            playerNameInputSection
        }
    }

    private var playerInfoSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("addplayer.info.title".localized())
                .font(.headline)

            VStack(alignment: .leading, spacing: 4) {
                Text("addplayer.info.line1".localized())
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("addplayer.info.line2".localized())
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("addplayer.info.line3".localized())
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("addplayer.info.line4".localized())
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var playerNameInputSection: some View {
        VStack(alignment: .leading) {
            Text("addplayer.name.label".localized())
                .font(.headline)
            TextField(
                "addplayer.name.placeholder".localized(),
                text: $playerName,
            )
            .textFieldStyle(.roundedBorder)
            .popover(isPresented: $showErrorPopover, arrowEdge: .top) {
                if let errorMessage = playerNameError {
                    Text(errorMessage)
                        .padding()
                        .presentationCompactAdaptation(.popover)
                }
            }
            .onChange(of: playerName) { _, newValue in
                Task {
                    await checkPlayerName(newValue)
                }
            }
        }
    }

    private func errorMessage(for name: String) async -> String? {
        guard !name.isEmpty else { return nil }
        if !PlayerUtils.isValidOfflineNameCharacters(name) {
            return "addplayer.name.error.invalid_characters".localized()
        }
        if !PlayerUtils.isValidOfflineNameLength(name) {
            return "addplayer.name.error.invalid_length".localized()
        }
        if await playerListViewModel.playerExists(name: name) {
            return "addplayer.name.error.duplicate".localized()
        }
        return nil
    }

    private func checkPlayerName(_ name: String) async {
        let error = await errorMessage(for: name)
        guard name == playerName else { return }
        playerNameError = error
        let hasError = error != nil
        isPlayerNameValid = PlayerUtils.isValidOfflineName(name) && !hasError
        showErrorPopover = hasError
    }
}
