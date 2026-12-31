//
//  ModrinthDetailView.swift
//  ResourceFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import AppKit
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
    let scannedDetailIds: Set<String>

    @State private var viewModel = ModrinthSearchViewModel()
    @Binding var searchText: String
    @State private var coordinator = ModrinthDetailCoordinatorViewModel()
    /// Project IDs that cannot be selected: either still being checked or already installed.
    @State private var unavailableProjectIds: Set<String> = []
    @State private var rowFrameStore = ResourceRowFrameStore()
    @Environment(ResourceFilterState.self)
    private var filterState
    @Environment(FavoriteStore.self)
    private var favoriteStore
    @Environment(ResourceDetailState.self)
    private var detailState

    private var multiSelect: ResourceMultiSelectState {
        detailState.multiSelect
    }

    init(
        query: String,
        selectedProjectId: Binding<String?>,
        gameInfo: GameVersionInfo?,
        selectedItem: Binding<SidebarItem>,
        gameType: Bool,
        header: AnyView? = nil,
        scannedDetailIds: Set<String> = [],
        searchText: Binding<String> = .constant(""),
    ) {
        self.query = query
        _selectedProjectId = selectedProjectId
        self.gameInfo = gameInfo
        _selectedItem = selectedItem
        self.gameType = gameType
        self.header = header
        self.scannedDetailIds = scannedDetailIds
        _searchText = searchText
    }

    var body: some View {
        @Bindable var detailState = detailState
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
        .onPreferenceChange(ResourceRowFramePreferenceKey.self) { frames in
            rowFrameStore.frames = frames
        }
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
        .onChange(of: currentSearchContext) { _, _ in
            multiSelect.reset()
        }
        .onChange(of: detailState.supportsMultiSelect, initial: true) { _, enabled in
            if !enabled {
                multiSelect.reset()
            }
        }
        .onChange(of: gameInfo?.id) { _, _ in
            multiSelect.reset()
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
        .sheet(isPresented: $detailState.showBatchInstallSheet, onDismiss: multiSelect.reset) {
            if let gameInfo {
                BatchResourceInstallSheet(
                    projects: multiSelect.projects,
                    details: detailState.batchInstallDetails,
                    gameInfo: gameInfo,
                    isPresented: $detailState.showBatchInstallSheet,
                )
            }
        }
        .errorHandler(container.core.errorHandler)
        .task(id: installationCheckKey) {
            await refreshInstalledProjectIds()
        }
        .onDisappear {
            clearSearch()
            multiSelect.reset()
            Task { await ResourceInstallationChecker.clearCache() }
        }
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
            let selectedProjectIdBinding = $selectedProjectId
            let selectedItemBinding = $selectedItem
            let resourceType = ResourceType(rawValue: query)
            let coordinator = coordinator
            let viewModel = viewModel
            let context = currentSearchContext
            let multiSelect = multiSelect
            let allowsMultiSelect = detailState.supportsMultiSelect
            let unavailableIds = unavailableProjectIds
            let projects = viewModel.results
            let rowFrames = rowFrameStore
            let onDragSelection: (String, CGPoint) -> Void = { anchorId, location in
                ResourceDragSelection.appendRange(
                    anchorId: anchorId,
                    location: location,
                    projects: projects,
                    frames: rowFrames.frames,
                    unavailableIds: unavailableIds,
                    multiSelect: multiSelect,
                )
            }
            let onRowTap: (ModrinthProject) -> Void = { mod in
                let modifiers = NSEvent.modifierFlags
                if allowsMultiSelect, modifiers.contains(.command) {
                    guard !unavailableIds.contains(mod.projectId) else { return }
                    multiSelect.toggle(mod)
                } else if allowsMultiSelect, modifiers.contains(.shift) {
                    ResourceDragSelection.handleShiftClick(
                        projectId: mod.projectId,
                        projects: projects,
                        unavailableIds: unavailableIds,
                        multiSelect: multiSelect,
                    )
                } else {
                    selectedProjectIdBinding.wrappedValue = mod.projectId
                    if let resourceType {
                        selectedItemBinding.wrappedValue = .resource(resourceType)
                    }
                }
            }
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
                    isSelected: allowsMultiSelect && multiSelect.contains(mod.projectId),
                    isUnavailable: unavailableIds.contains(mod.projectId),
                )
                .padding(.vertical, ModrinthConstants.UIConstants.verticalPadding)
                .listRowInsets(
                    EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8),
                )
                .listRowSeparator(.hidden)
                .contentShape(.rect)
                .onTapGesture {
                    onRowTap(mod)
                }
                .resourceRowSelection(
                    projectId: mod.projectId,
                    allowsDrag: allowsMultiSelect && !unavailableIds.contains(mod.projectId),
                    onDrag: onDragSelection,
                )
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

    private struct InstallationCheckKey: Equatable {
        let query: String
        let gameId: String?
        let projectIds: [String]
        let scannedDetailIds: Set<String>
        let selectedVersions: [String]
        let selectedLoaders: [String]
    }

    private var installationCheckKey: InstallationCheckKey {
        InstallationCheckKey(
            query: query,
            gameId: gameInfo?.id,
            projectIds: viewModel.results.map(\.projectId),
            scannedDetailIds: scannedDetailIds,
            selectedVersions: filterState.selectedVersions,
            selectedLoaders: filterState.selectedLoaders,
        )
    }

    /// Resolves which search results are already installed in the current game.
    private func refreshInstalledProjectIds() async {
        guard let gameInfo,
              case .game = selectedItem,
              !scannedDetailIds.isEmpty,
              AppConstants.validResourceTypes.contains(query.lowercased()) else {
            unavailableProjectIds = []
            return
        }

        unavailableProjectIds = Set(viewModel.results.map(\.projectId))
        let checkers = viewModel.results.map { project in
            (
                project.projectId,
                ResourceInstallationChecker(
                    project: project,
                    resourceType: query,
                    selectedVersions: filterState.selectedVersions,
                    selectedLoaders: filterState.selectedLoaders,
                    gameInfo: gameInfo,
                ),
            )
        }

        var installed = Set<String>()
        await withTaskGroup(of: (String, Bool).self) { group in
            for (projectId, checker) in checkers {
                group.addTask {
                    guard let keys = try? await checker.candidateKeys() else { return (projectId, false) }
                    return (projectId, !keys.isDisjoint(with: scannedDetailIds))
                }
            }
            for await (projectId, isInstalled) in group where isInstalled {
                installed.insert(projectId)
            }
        }
        guard !Task.isCancelled else { return }
        unavailableProjectIds = installed
        multiSelect.remove(installed)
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
