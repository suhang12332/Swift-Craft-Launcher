//
//  ModrinthDetailCoordinatorViewModel.swift
//  ResourceFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import Observation

/// Captures the search parameters used for a Modrinth search query.
struct ModrinthSearchContext: Equatable {
    let query: String
    let selectedVersions: [String]
    let selectedCategories: [String]
    let selectedFeatures: [String]
    let selectedResolutions: [String]
    let selectedPerformanceImpact: [String]
    let selectedLoader: [String]
    let gameType: Bool
    let dataSource: DataSource
    let searchText: String
    /// Whether the search is restricted to locally stored favorite projects.
    let favoritesOnly: Bool
}

/// Coordinates pagination, debounce, and error handling for Modrinth search.
@MainActor
@Observable
final class ModrinthDetailCoordinatorViewModel {
    private(set) var searchContext: ModrinthSearchContext?

    private var currentPage: Int = 1
    private var searchTask: Task<Void, Never>?

    init() { }

    /// Cancels the pending search or page request.
    func cancelSearch() {
        searchTask?.cancel()
        searchTask = nil
        searchContext = nil
    }

    /// Starts a fresh search, optionally waiting for text input to settle.
    func triggerSearch(
        searchViewModel: ModrinthSearchViewModel,
        context: ModrinthSearchContext,
        debounced: Bool = false,
    ) {
        cancelSearch()
        searchContext = context
        startSearch(searchViewModel: searchViewModel, context: context, page: 1, debounced: debounced)
    }

    /// Loads the next page of results if the current item is near the end of the list.
    /// - Parameters:
    ///   - currentItem: The current project item triggering the pagination check.
    ///   - searchViewModel: The search view model.
    ///   - context: The search context.
    func loadNextPageIfNeeded(
        currentItem: ModrinthProject,
        searchViewModel: ModrinthSearchViewModel,
        context: ModrinthSearchContext,
    ) {
        guard searchTask == nil,
              searchContext == context,
              searchViewModel.hasMoreResults
        else { return }

        guard let index = searchViewModel.results.firstIndex(where: { $0.projectId == currentItem.projectId }) else {
            return
        }

        let thresholdIndex = max(searchViewModel.results.count - 5, 0)
        guard index >= thresholdIndex else { return }

        startSearch(searchViewModel: searchViewModel, context: context, page: currentPage + 1)
    }

    private func startSearch(
        searchViewModel: ModrinthSearchViewModel,
        context: ModrinthSearchContext,
        page: Int,
        debounced: Bool = false,
    ) {
        searchTask = Task {
            defer {
                if !Task.isCancelled {
                    searchTask = nil
                }
            }

            do {
                if debounced {
                    try await Task.sleep(for: .milliseconds(500))
                }
                try Task.checkCancellation()
                try await performSearchThrowing(searchViewModel: searchViewModel, context: context, page: page)
                try Task.checkCancellation()
                currentPage = page
                preloadImages(searchViewModel: searchViewModel)
            } catch {
                guard !Task.isCancelled, !(error is CancellationError) else { return }
                let globalError = GlobalError.from(error)
                AppLog.resource.error("Search failed: \(globalError.localizedDescription)")
                DIContainer.shared.core.errorHandler.handle(globalError)
            }
        }
    }

    private func performSearchThrowing(
        searchViewModel: ModrinthSearchViewModel,
        context: ModrinthSearchContext,
        page: Int,
    ) async throws {
        let append = page > 1
        guard !context.query.isEmpty else {
            searchViewModel.clearResults()
            throw GlobalError.validation(
                i18nKey: "error.validation.query_type_empty",
                level: .notification,
                message: "context.query is empty, searchText='\(context.searchText)'",
            )
        }

        // Favorites-only mode with no favorites resolves to an empty list
        // locally. Skip the search (and its loading state) so the list does not
        // flash placeholder rows before it goes empty.
        if context.favoritesOnly, !append {
            let store = DIContainer.shared.core.favoriteStore
            let firstId = store.favoriteIdsPage(
                type: context.query,
                dataSource: context.dataSource,
                after: nil,
                limit: 1,
            )
            if firstId.isEmpty {
                searchViewModel.clearResults()
                return
            }
        }

        try await searchViewModel.search(
            query: context.searchText,
            projectType: context.query,
            filterOptions: FilterOptions(
                versions: context.selectedVersions,
                categories: context.selectedCategories,
                features: context.selectedFeatures,
                resolutions: context.selectedResolutions,
                performanceImpact: context.selectedPerformanceImpact,
                loaders: context.selectedLoader,
            ),
            page: page,
            append: append,
            dataSource: context.dataSource,
            favoritesOnly: context.favoritesOnly,
        )
    }

    private func preloadImages(searchViewModel: ModrinthSearchViewModel) {
        _ = searchViewModel.results
            .prefix(20)
            .compactMap(\.iconUrl)
            .compactMap(URL.init(string:))
    }
}
