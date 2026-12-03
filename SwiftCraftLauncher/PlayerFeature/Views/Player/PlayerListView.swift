//
//  PlayerListView.swift
//  PlayerFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// Displays a player list popover with selection and deletion capabilities.
struct PlayerListView: View {
    @Environment(PlayerListViewModel.self)
    private var playerListViewModel
    // periphery:ignore - used indirectly through $ binding
    @State private var playerToDelete: Player?
    @State private var showingPlayerListPopover = false

    var body: some View {
        Button {
            showingPlayerListPopover.toggle()
        } label: {
            PlayerSelectorLabel(selectedPlayer: playerListViewModel.currentPlayer)
                .applyPointerHandIfAvailable()
        }
        .buttonStyle(.borderless)
        .popover(isPresented: $showingPlayerListPopover, arrowEdge: .top) {
            ForEach(playerListViewModel.players) { player in
                PlayerListItemView(player: player, playerListViewModel: playerListViewModel, playerToDelete: $playerToDelete, showingPlayerListPopover: $showingPlayerListPopover)
            }
            .padding()
        }
        .deleteConfirmationDialog(
            pendingDeletion: $playerToDelete,
            title: "player.remove".localized(),
            message: { player in
                String(format: "player.remove.confirm".localized(), player.name)
            },
            delete: { player in
                _ = playerListViewModel.deletePlayer(byID: player.id)
            },
        )
    }
}

private struct PlayerSelectorLabel: View {
    // periphery:ignore - read through SwiftUI's ViewBuilder
    let selectedPlayer: Player?

    var body: some View {
        if let selectedPlayer {
            HStack(spacing: 8) {
                PlayerAvatarView(player: selectedPlayer, size: 32)
                Text(selectedPlayer.name)
                    .foregroundColor(.primary)
                    .font(.headline)
                    .lineLimit(1)
            }
        }
    }
}

private struct PlayerListItemView: View {
    let player: Player
    let playerListViewModel: PlayerListViewModel
    @Binding var playerToDelete: Player?
    @Binding var showingPlayerListPopover: Bool

    var body: some View {
        HStack {
            Button {
                playerListViewModel.setCurrentPlayer(byID: player.id)
                showingPlayerListPopover = false
            } label: {
                PlayerAvatarView(player: player, size: 36)
                Text(player.name)
            }
            .buttonStyle(.plain)
            Spacer(minLength: 64)
            Button {
                playerToDelete = player
            } label: {
                Image(systemName: "trash.fill")
                    .help("player.remove".localized())
            }
            .buttonStyle(.borderless)
        }
    }
}

private struct PlayerAvatarView: View {
    let player: Player
    var size: CGFloat

    var body: some View {
        MinecraftSkinUtils(type: player.isRemote ? .url : .asset, src: player.avatarName, size: size)
            .id(player.id)
            .id(player.avatarName)
    }
}
