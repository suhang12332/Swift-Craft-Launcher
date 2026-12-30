//
//  CategoryContentView.swift
//  ResourceFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// Displays category filter sections for a given project type.
struct CategoryContentView: View {
    @Environment(DIContainer.self)
    private var container
    let project: String
    @State private var viewModel: CategoryContentViewModel
    let type: SidebarItem.Kind
    @Bindable var filterState: ResourceFilterState
    let gameVersion: String?
    let gameLoader: String?

    init(
        project: String,
        type: SidebarItem.Kind,
        filterState: ResourceFilterState,
        gameVersion: String? = nil,
        gameLoader: String? = nil,
    ) {
        self.project = project
        self.type = type
        self.filterState = filterState
        self.gameVersion = gameVersion
        self.gameLoader = gameLoader
        _viewModel = State(
            wrappedValue: CategoryContentViewModel(project: project),
        )
    }

    var body: some View {
        VStack {
            if let error = viewModel.error {
                errorView(error)
            } else {
                if type == .resource {
                    versionSection
                }
                if project != ProjectType.minecraftJavaServer {
                    categorySection
                }
                projectSpecificSections
            }
        }
        .task {
            await loadDataWithErrorHandling()
            setupDefaultSelections()
        }
        .onDisappear {
            viewModel.clearCache()
        }
    }

    private func setupDefaultSelections() {
        if let gameVersion {
            filterState.selectedVersions = VersionFilter.allowsCrossVersionInstall(for: project) ? [] : [gameVersion]
        }
        if let gameLoader {
            if project != ResourceType.shader.rawValue, project != ResourceType.minecraftJavaServer.rawValue {
                filterState.selectedLoaders = [gameLoader]
            } else {
                filterState.selectedLoaders = []
            }
        }
    }

    private func loadDataWithErrorHandling() async {
        do {
            try await loadDataThrowing()
        } catch {
            let globalError = GlobalError.from(error)
            AppLog.resource.error("Failed to load category data: \(globalError.localizedDescription)")
            container.core.errorHandler.handle(globalError)
            viewModel.setError(globalError)
        }
    }

    private func loadDataThrowing() async throws {
        guard !project.isEmpty else {
            throw GlobalError.validation(
                i18nKey: "error.validation.project_type_empty",
                level: .notification,
                message: "project type parameter is empty",
            )
        }

        await viewModel.loadData()
    }

    private var categorySection: some View {
        section(
            title: "filter.category",
            items: categoryItems(viewModel.categories),
            selectedItems: $filterState.selectedCategories,
        )
    }

    private var versionSection: some View {
        CategorySectionView(
            title: "filter.version",
            items: viewModel.versions.map {
                FilterItem(id: $0.id, name: $0.id)
            },
            selectedItems: $filterState.selectedVersions,
            isLoading: viewModel.isLoading,
            isVersionSection: true,
        )
    }

    private var loaderSection: some View {
        section(
            title: "filter.loader",
            items: filteredLoaders.map {
                FilterItem(id: $0.name, name: $0.name)
            },
            selectedItems: $filterState.selectedLoaders,
        )
    }

    @ViewBuilder private var projectSpecificSections: some View {
        switch project {
        case ProjectType.modpack, ProjectType.mod:
            if type == .resource {
                loaderSection
            }
            environmentSection
        case ProjectType.minecraftJavaServer:
            serverMetaSection
            serverGameplaySection
            serverFeaturesSection
            serverCommunitySection
        case ProjectType.resourcepack:
            resourcePackSections
        case ProjectType.shader:
            if filterState.dataSource == .modrinth {
                loaderSection
            }
            shaderSections
        default:
            EmptyView()
        }
    }

    private var environmentSection: some View {
        section(
            title: "filter.environment",
            items: environmentItems,
            selectedItems: $filterState.selectedFeatures,
        )
    }

    @ViewBuilder private var resourcePackSections: some View {
        section(
            title: "filter.behavior",
            items: categoryItems(viewModel.features),
            selectedItems: $filterState.selectedFeatures,
        )
        section(
            title: "filter.resolutions",
            items: categoryItems(viewModel.resolutions),
            selectedItems: $filterState.selectedResolutions,
        )
    }

    @ViewBuilder private var shaderSections: some View {
        if filterState.dataSource == .modrinth {
            section(
                title: "filter.behavior",
                items: categoryItems(viewModel.features),
                selectedItems: $filterState.selectedFeatures,
            )
            section(
                title: "filter.performance",
                items: categoryItems(viewModel.performanceImpacts),
                selectedItems: $filterState.selectedPerformanceImpact,
            )
        }
    }

    private var serverMetaSection: some View {
        section(
            title: "filter.server.meta",
            items: categoryItems(viewModel.metas),
            selectedItems: $filterState.selectedCategories,
        )
    }

    private var serverGameplaySection: some View {
        section(
            title: "filter.server.gameplay",
            items: categoryItems(viewModel.plays),
            selectedItems: $filterState.selectedFeatures,
        )
    }

    private var serverFeaturesSection: some View {
        section(
            title: "filter.server.features",
            items: categoryItems(viewModel.serverFeatures),
            selectedItems: $filterState.selectedResolutions,
        )
    }

    private var serverCommunitySection: some View {
        section(
            title: "filter.server.community",
            items: categoryItems(viewModel.communitys),
            selectedItems: $filterState.selectedPerformanceImpact,
        )
    }

    private func section(
        title: String,
        items: [FilterItem],
        selectedItems: Binding<[String]>,
    ) -> some View {
        CategorySectionView(
            title: title,
            items: items,
            selectedItems: selectedItems,
            isLoading: viewModel.isLoading,
        )
    }

    private func categoryItems(_ categories: [Category]) -> [FilterItem] {
        categories.map { FilterItem(id: $0.name, name: $0.name) }
    }

    private var filteredLoaders: [Loader] {
        viewModel.loaders.filter {
            $0.supported_project_types.contains(project)
        }
    }

    private var environmentItems: [FilterItem] {
        [
            FilterItem(id: AppConstants.EnvironmentTypes.client, name: "environment.client".localized()),
            FilterItem(id: AppConstants.EnvironmentTypes.server, name: "environment.server".localized()),
        ]
    }
}
