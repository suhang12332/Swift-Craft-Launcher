//
//  MainViewPresentationModifier.swift
//  MainFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// Attaches main-window presentation layers including export sheets, deletion confirmation, startup announcement, and alerts.
struct MainViewPresentationModifier: ViewModifier {
    @State private var gameDialogsPresenter: GameDialogsPresenter
    let container: DIContainer
    var detailState: ResourceDetailState

    @Environment(GameRepository.self)
    private var gameRepository

    @Environment(PlayerListViewModel.self)
    private var playerListViewModel

    private var alertPresenter: MainAlertPresenter {
        container.ui.mainAlertPresenter
    }

    @State private var startupAnnouncementViewModel = StartupAnnouncementViewModel()
    @State private var showStartupInfo = false
    @State private var hasPresentedStartupInfo = false

    init(
        detailState: ResourceDetailState,
        gameDialogsPresenter: GameDialogsPresenter,
        container: DIContainer,
    ) {
        self.detailState = detailState
        self.gameDialogsPresenter = gameDialogsPresenter
        self.container = container
    }

    func body(content: Content) -> some View {
        @Bindable var gameDialogsPresenter = gameDialogsPresenter
        @Bindable var detailState = detailState

        content
            .sheet(item: $gameDialogsPresenter.gameForExport) { game in
                ModPackExportSheet(gameInfo: game)
            }
            .sheet(item: $gameDialogsPresenter.gamePendingLoaderUpdate) { game in
                GameLoaderUpdateView(gameInfo: game, mode: gameDialogsPresenter.pendingLoaderUpdateMode)
                    .presentationBackgroundInteraction(.automatic)
            }
            .onOpenURL { url in
                Task {
                    await playerListViewModel.loadPlayersIfNeeded()
                    if playerListViewModel.currentPlayer == nil {
                        container.core.errorHandler.presentResourcePrecondition(.noPlayer)
                    } else {
                        container.ui.openURLModPackImportPresenter.handle(url: url)
                    }
                }
            }
            .task {
                await startupAnnouncementViewModel.checkAnnouncementIfNeeded()
            }
            .onChange(of: startupAnnouncementViewModel.hasAnnouncement) { _, hasAnnouncement in
                guard
                    hasAnnouncement,
                    startupAnnouncementViewModel.announcementData != nil,
                    !hasPresentedStartupInfo
                else { return }
                hasPresentedStartupInfo = true
                showStartupInfo = true
            }
            .sheet(isPresented: $showStartupInfo) {
                StartupInfoSheetView(announcementData: startupAnnouncementViewModel.announcementData)
            }
            .mainAlert(alertPresenter)
            .deleteConfirmationDialog(
                pendingDeletion: $gameDialogsPresenter.gamePendingDeletion,
                title: "delete.title".localized(),
                message: { game in
                    String(format: "delete.game.confirm".localized(), game.gameName)
                },
                delete: { game in
                    container.core.gameActionManager.deleteGame(
                        game: game,
                        gameRepository: gameRepository,
                        selectedItem: $detailState.selectedItem,
                        gameType: $detailState.gameType,
                    )
                },
            )
    }
}

extension View {
    func mainViewPresentations(
        container: DIContainer,
        detailState: ResourceDetailState,
    ) -> some View {
        modifier(
            MainViewPresentationModifier(
                detailState: detailState,
                gameDialogsPresenter: container.ui.gameDialogsPresenter,
                container: container,
            ),
        )
    }
}
