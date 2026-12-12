//
//  GameLocalResourceView.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

// A searchable list view for browsing locally installed game resources.
import SwiftUI

struct GameLocalResourceView: View {
    @Environment(DIContainer.self)
    private var container
    let game: GameVersionInfo
    let query: String
    let header: AnyView?
    @Binding var selectedItem: SidebarItem
    @Binding var selectedProjectId: String?
    @Binding var searchText: String
    let localFilter: LocalResourceFilter

    @State private var viewModel = GameLocalResourceViewModel()

    private struct Context: Equatable {
        let gameID: String
        let gameName: String
        let query: String
        let filter: LocalResourceFilter
    }

    private var context: Context {
        Context(gameID: game.id, gameName: game.gameName, query: query, filter: localFilter)
    }

    var body: some View {
        List {
            if let header {
                header
                    .listRowSeparator(.hidden)
            }
            GameLocalResourceListContent(
                game: game,
                query: query,
                viewModel: viewModel,
                selectedItem: $selectedItem,
                selectedProjectId: $selectedProjectId,
            )
            if viewModel.isLoadingMore {
                LoadingMoreIndicatorView()
                    .listRowSeparator(.hidden)
            }
        }
        .overlay {
            if viewModel.isLoadingResources, viewModel.scannedResources.isEmpty {
                ProgressView()
                    .controlSize(.small)
            }
        }
        .listStyle(.plain)
        .searchable(
            text: $searchText,
            placement: .toolbar,
            prompt: "search.resources".localized(),
        )
        .onChange(of: context, initial: true) { previous, current in
            if previous.query != current.query {
                searchText = ""
            }
            viewModel.updateContext(
                game: game,
                query: query,
                localFilter: localFilter,
                searchText: searchText,
            )
        }
        .onDisappear {
            viewModel.onDisappear()
        }
        .onReceive(NotificationCenter.default.publisher(for: .localResourceChanged)) { notification in
            guard notification.matchesResource(gameName: game.gameName, query: query) else { return }
            viewModel.refreshResources()
        }
        .onChange(of: searchText) { _, newValue in
            viewModel.onSearchTextChanged(newValue)
        }
        .errorHandler(container.core.errorHandler)
    }
}
