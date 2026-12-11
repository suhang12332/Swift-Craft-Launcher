//
//  ModrinthDetailView.swift
//  ResourceFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// Displays search results for Modrinth projects with filtering and pagination.
struct ModrinthDetailView: View {
    @Environment(DIContainer.self)
    private var container
    let query: String
    @Binding var selectedProjectId: String?
    let gameInfo: GameVersionInfo?
    @Binding var selectedItem: SidebarItem
    let gameType: Bool
    let header: AnyView?
    @Binding var scannedDetailIds: Set<String> // detail IDs from the parent for fast lookup

    @State private var viewModel = ModrinthSearchViewModel()
    @Binding var searchText: String
    @State private var coordinator = ModrinthDetailCoordinatorViewModel()
    @Environment(ResourceFilterState.self)
    private var filterState
    @Environment(FavoriteStore.self)
    private var favoriteStore

    init(
        query: String,
        selectedProjectId: Binding<String?>,
        gameInfo: GameVersionInfo?,
        selectedItem: Binding<SidebarItem>,
        gameType: Bool,
        header: AnyView? = nil,
        scannedDetailIds: Binding<Set<String>> = .constant([]),
        searchText: Binding<String> = .constant(""),
    ) {
        self.query = query
        _selectedProjectId = selectedProjectId
        self.gameInfo = gameInfo
        _selectedItem = selectedItem
        self.gameType = gameType
        self.header = header
        _scannedDetailIds = scannedDetailIds
        _searchText = searchText
    }

    var body: some View {
        List {
            if let header {
                header
                    .listRowSeparator(.hidden)
            }
            listContent
            if viewModel.isLoadingMore {
                LoadingMoreIndicatorView()
                    .listRowSeparator(.hidden)
            }
        }
        .listStyle(.plain)
        .onChange(of: currentSearchContext, initial: true) { previous, context in
            guard context.gameType else {
                clearSearch()
                return
            }
            // Let the cleared text trigger the search for the new resource type.
            if previous.query != context.query, !context.searchText.isEmpty {
                clearSearch()
                searchText = ""
                return
            }
            coordinator.triggerSearch(
                searchViewModel: viewModel,
                context: context,
                debounced: previous.searchText != context.searchText && !context.searchText.isEmpty,
            )
        }
        // Apply removals locally when no response can put the removed rows back.
        .onChange(of: favoriteStore.favoriteIds) { oldValue, newValue in
            guard filterState.showFavoritesOnly, coordinator.searchContext == currentSearchContext else { return }

            let oldIds = oldValue[query] ?? []
            let newIds = newValue[query] ?? []
            guard oldIds != newIds else { return }

            let wantsCurseForge = filterState.dataSource == .curseforge
            let addedIds = newIds
                .subtracting(oldIds)
                .filter { $0.asProjectId.isCurseForge == wantsCurseForge }
            let removedIds = oldIds
                .subtracting(newIds)
                .filter { $0.asProjectId.isCurseForge == wantsCurseForge }
            let isLoading = viewModel.isLoading || viewModel.isLoadingMore
            if !addedIds.isEmpty || (!removedIds.isEmpty && isLoading) {
                reloadSearchResults()
                return
            }
            viewModel.removeProjects(withIds: Set(removedIds))

            // If all loaded rows were removed while more favorites remain,
            // there is no row left to trigger the next infinite-scroll page.
            if viewModel.results.isEmpty, viewModel.hasMoreResults {
                reloadSearchResults()
            }
        }
        .searchable(
            text: $searchText,
            placement: .toolbar,
            prompt: "search.resources".localized(),
        )

        .errorHandler(container.core.errorHandler)
        .onDisappear(perform: clearSearch)
    }

    /// Clears the current results and searches again with the latest context.
    private func reloadSearchResults() {
        coordinator.triggerSearch(searchViewModel: viewModel, context: currentSearchContext)
    }

    private func clearSearch() {
        coordinator.cancelSearch()
        viewModel.clearResults()
    }

    @ViewBuilder private var listContent: some View {
        if viewModel.isLoading {
            ModrinthDetailListSkeletonRows()
        } else {
            // SwiftUI keeps every row's closures alive while its project stays in `results`.
            // Closures that read `self` copy this whole view struct into each of them, so the
            // row closures capture only these small values.
            let scannedIds = $scannedDetailIds
            let selectedProjectIdBinding = $selectedProjectId
            let selectedItemBinding = $selectedItem
            let resourceType = ResourceType(rawValue: query)
            let coordinator = coordinator
            let viewModel = viewModel
            let context = currentSearchContext
            ForEach(viewModel.results, id: \.projectId) { mod in
                ModrinthDetailCardView(
                    project: mod,
                    selectedVersions: filterState.selectedVersions,
                    selectedLoaders: filterState.selectedLoaders,
                    gameInfo: gameInfo,
                    query: query,
                    type: true,
                    selectedItem: selectedItem,
                    scannedDetailIds: scannedDetailIds,
                ) { hash in
                    scannedIds.wrappedValue.insert(hash)
                }
                .padding(.vertical, ModrinthConstants.UIConstants.verticalPadding)
                .listRowInsets(
                    EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8),
                )
                .listRowSeparator(.hidden)
                .contentShape(Rectangle())
                .onTapGesture {
                    selectedProjectIdBinding.wrappedValue = mod.projectId
                    if let resourceType {
                        selectedItemBinding.wrappedValue = .resource(resourceType)
                    }
                }
                .onAppear {
                    coordinator.loadNextPageIfNeeded(
                        currentItem: mod,
                        searchViewModel: viewModel,
                        context: context,
                    )
                }
            }
        }
    }

    private var currentSearchContext: ModrinthSearchContext {
        ModrinthSearchContext(
            query: query,
            selectedVersions: filterState.selectedVersions,
            selectedCategories: filterState.selectedCategories,
            selectedFeatures: filterState.selectedFeatures,
            selectedResolutions: filterState.selectedResolutions,
            selectedPerformanceImpact: filterState.selectedPerformanceImpact,
            selectedLoader: filterState.selectedLoaders,
            gameType: gameType,
            dataSource: filterState.dataSource,
            searchText: searchText,
            favoritesOnly: filterState.showFavoritesOnly,
        )
    }
}
