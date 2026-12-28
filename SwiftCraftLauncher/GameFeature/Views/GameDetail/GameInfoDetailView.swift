//
//  GameInfoDetailView.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

// Displays game information details with local and remote resource browsing.
import SwiftUI

struct GameInfoDetailView: View {
    @Environment(DIContainer.self)
    private var container
    let game: GameVersionInfo

    let query: String
    @Binding var selectedProjectId: String?
    let gameType: Bool
    @Environment(GameRepository.self)
    private var gameRepository
    @Binding var selectedItem: SidebarItem
    @Binding var searchText: String
    let localResourceFilter: LocalResourceFilter
    @State private var ioViewModel = GameInfoDetailIOViewModel()

    @State private var scannedResources: Set<String> = []
    @State private var header: AnyView?
    @State private var showIconFilePicker = false

    private struct RefreshKey: Equatable {
        let gameID: String
        let gameName: String
        let gameType: Bool
        let query: String
    }

    private var refreshKey: RefreshKey {
        RefreshKey(gameID: game.id, gameName: game.gameName, gameType: gameType, query: query)
    }

    init(
        game: GameVersionInfo,
        query: String,
        selectedProjectId: Binding<String?>,
        gameType: Bool,
        selectedItem: Binding<SidebarItem>,
        searchText: Binding<String>,
        localResourceFilter: LocalResourceFilter,
    ) {
        self.game = game
        self.query = query
        _selectedProjectId = selectedProjectId
        self.gameType = gameType
        _selectedItem = selectedItem
        _searchText = searchText
        self.localResourceFilter = localResourceFilter
    }

    var body: some View {
        Group {
            if gameType {
                ModrinthDetailView(
                    query: query,
                    selectedProjectId: $selectedProjectId,
                    gameInfo: game,
                    selectedItem: $selectedItem,
                    gameType: gameType,
                    header: header,
                    scannedDetailIds: scannedResources,
                    searchText: $searchText,
                )
            } else {
                GameLocalResourceView(
                    game: game,
                    query: query,
                    header: header,
                    selectedItem: $selectedItem,
                    selectedProjectId: $selectedProjectId,
                    searchText: $searchText,
                    localFilter: localResourceFilter,
                )
            }
        }
        .onChange(of: refreshKey, initial: true) { previous, current in
            if previous != current {
                scannedResources = []
            }
            refreshInstalledResources()
        }
        .onChange(of: game.gameName, initial: true) { _, name in
            refreshStorageInfo(for: name)
            updateHeaders()
        }
        .onChange(of: game.modLoader) { _, _ in
            updateHeaders()
        }
        .onChange(of: game.modVersion) { _, _ in
            updateHeaders()
        }
        .onReceive(NotificationCenter.default.publisher(for: .localResourceChanged)) { notification in
            if notification.userInfo?["gameName"] as? String == game.gameName, notification.userInfo?["folder"] != nil {
                refreshStorageInfo(for: game.gameName, debounce: true)
            }
            guard notification.matchesResource(gameName: game.gameName, query: query) else { return }
            refreshInstalledResources()
        }
        .onChange(of: container.core.profileStorageManager.storageInfo) { _, _ in
            updateHeaders()
        }
        .onDisappear {
            scanTask?.cancel()
            scanTask = nil
            iconSaveTask?.cancel()
            iconSaveTask = nil
            storageTask?.cancel()
            storageTask = nil
            container.core.profileStorageManager.storageInfo = ProfileStorageInfo(archiveCount: 0, totalSize: 0)
        }
        .fileImporter(
            isPresented: $showIconFilePicker,
            allowedContentTypes: [.png, .jpeg, .gif],
            allowsMultipleSelection: false,
        ) { result in
            handleIconFileSelection(result)
        }
    }

    @State private var scanTask: Task<Void, Never>?
    @State private var iconSaveTask: Task<Void, Never>?
    @State private var storageTask: Task<Void, Never>?

    private func refreshStorageInfo(for gameName: String, debounce: Bool = false) {
        storageTask?.cancel()
        storageTask = Task {
            if debounce {
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled else { return }
            }
            await container.core.profileStorageManager.calculateGameStorageInfo(gameName)
        }
    }

    private func updateHeaders() {
        let currentGame = gameRepository.games.first { $0.id == game.id } ?? game

        header = AnyView(
            GameHeaderListRow(
                game: currentGame,
                storageInfo: container.core.profileStorageManager.storageInfo,
            ) {
                showIconFilePicker = true
            },
        )
    }

    private func refreshInstalledResources() {
        scanTask?.cancel()
        guard gameType else { return }
        scanTask = Task {
            let detailIds = await ioViewModel.scanAllDetailIds(
                query: query,
                gameName: game.gameName,
            )
            guard !Task.isCancelled else { return }
            scannedResources = detailIds
        }
    }

    private func handleIconFileSelection(_ result: Result<[URL], Error>) {
        let gameName = game.gameName
        iconSaveTask?.cancel()
        iconSaveTask = Task {
            let success = await ioViewModel.saveGameIcon(from: result, gameName: gameName)
            guard !Task.isCancelled, success else { return }

            var updatedGame = gameRepository.games.first { $0.id == game.id } ?? game
            if updatedGame.gameIcon.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                updatedGame.gameIcon = AppConstants.defaultGameIcon
                do {
                    try await gameRepository.updateGame(updatedGame)
                } catch {
                    container.core.errorHandler.handle(error)
                }
            }
            guard !Task.isCancelled else { return }
            container.ui.iconRefreshNotifier.notifyRefresh(for: gameName)
            updateHeaders()
        }
    }
}
