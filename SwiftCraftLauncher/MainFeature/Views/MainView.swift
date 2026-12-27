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

    private var selectedProfile: URL? {
        guard case let .game(id) = detailState.selectedItem, let game = gameRepository.getGame(by: id) else { return nil }
        return AppPaths.profileDirectory(gameName: game.gameName)
    }

    var body: some View {
        NavigationSplitView {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 168, ideal: 168, max: 260)
        } content: {
            contentView
        } detail: {
            detailView
        }
        .environment(filterState)
        .environment(detailState)
        .onChange(of: detailState.selectedItem) { oldValue, newValue in
            navigationHandler?.handleSidebarItemChange(from: oldValue, to: newValue)
        }
        .onChange(of: container.core.selectedGameManager.selectedGameId) { _, newId in
            guard let gameId = newId else { return }
            if case .game(gameId) = detailState.selectedItem {
                return
            }
            detailState.selectedItem = .game(gameId)
        }
        .onChange(of: gameRepository.activeWorkingPath) { _, _ in
            detailState.selectedItem = .resource(.mod)
            detailState.gameType = true
        }
        .task(id: selectedProfile) {
            await gameRepository.setNotificationProfile(selectedProfile)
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
        await gameRepository.loadInitialDataIfNeeded()

        if let firstGame = gameRepository.games.first {
            detailState.selectedItem = .game(firstGame.id)
        }

        async let favorites: Void = container.core.favoriteStore.loadIfNeeded()
        async let players: Void = playerListViewModel.loadPlayersIfNeeded()
        _ = await (favorites, players)
    }
}
