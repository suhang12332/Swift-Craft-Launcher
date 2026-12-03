//
//  MainView.swift
//  MainFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI
import TouchBarSupport

/// Root navigation view that orchestrates the sidebar, content, and detail columns.
struct MainView: View {
    @Environment(DIContainer.self)
    var container
    // periphery:ignore - used indirectly through $ binding
    @State private var columnVisibility = NavigationSplitViewVisibility.all
    @State private var filterState = ResourceFilterState()
    @State private var detailState = ResourceDetailState()
    @State private var navigationHandler: SidebarNavigationHandler?
    @Environment(GameRepository.self)
    private var gameRepository
    @Environment(GameActionsProvider.self)
    private var gameActionsProvider
    @Environment(PlayerListViewModel.self)
    private var playerListViewModel
    @Environment(\.openSettings)
    private var openSettings

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 168, ideal: 168, max: 260)
        } content: {
            contentView
        } detail: {
            detailView
        }
        .environment(filterState)
        .environment(detailState)
        .modPackImportSheet()
        .onChange(of: detailState.selectedItem) { oldValue, newValue in
            navigationHandler?.handleSidebarItemChange(from: oldValue, to: newValue)
        }
        .onChange(of: container.core.selectedGameManager.selectedGameId) { _, newId in
            let selectedGame = newId.flatMap { gameRepository.getGame(by: $0) }
            Task {
                await container.core.modScanner.updateWatchedGame(selectedGame)
            }

            guard let gameId = newId else { return }
            if case .game(gameId) = detailState.selectedItem {
                return
            }
            detailState.selectedItem = .game(gameId)
        }
        .onChange(of: gameRepository.workingPathChanged) { _, _ in
            detailState.selectedItem = .resource(.mod)
            detailState.gameType = true
        }
        .task {
            navigationHandler = SidebarNavigationHandler(
                filterState: filterState,
                detailState: detailState,
                gameRepository: gameRepository,
                container: container,
            )
            await loadInitialAppData()
        }
        .mainViewPresentations(container: container, detailState: detailState)
        .gameCrashAlert()
        .onOpenURL { url in
            playerListViewModel.loadPlayersIfNeeded()
            if playerListViewModel.currentPlayer == nil {
                container.ui.gameDialogsPresenter.installAlert = .noPlayer
            } else {
                container.ui.openURLModPackImportPresenter.handle(url: url)
            }
        }
        .frame(minWidth: 900, minHeight: 500)
        .touchBarSupport(
            TouchBarSupportConfiguration.make(
                container: container,
                gameRepository: gameRepository,
                playerListViewModel: playerListViewModel,
                gameActionsProvider: gameActionsProvider,
            ) { openSettings() },
        )
    }

    @MainActor
    private func loadInitialAppData() async {
        playerListViewModel.loadPlayersIfNeeded()
        await gameRepository.loadInitialDataIfNeeded()

        if let firstGame = gameRepository.games.first {
            detailState.selectedItem = .game(firstGame.id)
            await container.core.modScanner.updateWatchedGame(firstGame)
        }
    }
}
