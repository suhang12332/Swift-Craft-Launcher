//
//  GameActionButtons.swift
//  MainFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// Provides action buttons for the selected game: launch/stop, show in Finder, import, and crash alert handling.
struct GameActionButtons: View {
    let game: GameVersionInfo
    @Environment(\.controlActiveState)
    private var controlActiveState

    @Environment(ResourceDetailState.self)
    private var detailState
    @Environment(GameActionsProvider.self)
    private var gameActionsProvider
    @Environment(\.openSettings)
    private var openSettings

    private var actions: GameActions {
        gameActionsProvider.actions(for: game)
    }

    var body: some View {
        let gameActions = actions

        Group {
            Button(action: gameActions.toggleGameState) {
                if gameActions.status == .launching {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Label(gameActions.status.actionTitle, systemImage: gameActions.status.symbolName)
                        .applyReplaceTransition()
                }
            }
            .id(controlActiveState)
            .help(gameActions.status.actionTitle)
            .disabled(gameActions.isLaunching)

            if !detailState.gameType,
               detailState.gameResourcesType == ResourceType.minecraftJavaServer.rawValue
               || gameActions.isModded {
                ResourceImportButton(
                    game: game,
                    gameResourcesType: detailState.gameResourcesType,
                )
            }

            Button(action: gameActions.showInFinder) {
                Label("game.path".localized(), systemImage: "folder")
            }
            .help("game.path".localized())

            Menu {
                GameContextMenu(game: game, placement: .toolbar) {
                    openSettings()
                }
            } label: {
                Label("more".localized(), systemImage: "hand.tap")
            }
            .help("more".localized())
        }
        .onAppear {
            actions.refreshStatus()
        }
        .onChange(of: gameActions.userId) { _, _ in
            actions.refreshStatus()
        }
    }
}
