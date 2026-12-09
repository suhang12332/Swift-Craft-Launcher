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
    @Binding var selectedCategories: [String]
    @Binding var selectedFeatures: [String]
    @Binding var selectedResolutions: [String]
    @Binding var selectedPerformanceImpacts: [String]
    @Binding var selectedVersions: [String]
    @Binding var selectedLoaders: [String]
    let type: String
    let gameVersion: String?
    let gameLoader: String?
    let dataSource: DataSource

    init(
        project: String,
        type: String,
        selectedCategories: Binding<[String]>,
        selectedFeatures: Binding<[String]>,
        selectedResolutions: Binding<[String]>,
        selectedPerformanceImpacts: Binding<[String]>,
        selectedVersions: Binding<[String]>,
        selectedLoaders: Binding<[String]>,
        gameVersion: String? = nil,
        gameLoader: String? = nil,
        dataSource: DataSource,
    ) {
        self.project = project
        self.type = type
        _selectedCategories = selectedCategories
        _selectedFeatures = selectedFeatures
        _selectedResolutions = selectedResolutions
        _selectedPerformanceImpacts = selectedPerformanceImpacts
        _selectedVersions = selectedVersions
        _selectedLoaders = selectedLoaders
        self.gameVersion = gameVersion
        self.gameLoader = gameLoader
        self.dataSource = dataSource
        _viewModel = State(
            wrappedValue: CategoryContentViewModel(project: project),
        )
    }

    var body: some View {
        VStack {
            if let error = viewModel.error {
                errorView(error)
            } else {
                if type == "resource" {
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
            selectedVersions = [gameVersion]
        }
        if let gameLoader {
            if project != ResourceType.shader.rawValue, project != ResourceType.minecraftJavaServer.rawValue {
                selectedLoaders = [gameLoader]
            } else {
                selectedLoaders = []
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
            selectedItems: $selectedCategories,
        )
    }

    private var versionSection: some View {
        CategorySectionView(
            title: "filter.version",
            items: viewModel.versions.map {
                FilterItem(id: $0.id, name: $0.id)
            },
            selectedItems: $selectedVersions,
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
            selectedItems: $selectedLoaders,
        )
    }

    @ViewBuilder private var projectSpecificSections: some View {
        switch project {
        case ProjectType.modpack, ProjectType.mod:
            if type == "resource" {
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
            if dataSource == .modrinth {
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
            selectedItems: $selectedFeatures,
        )
    }

    @ViewBuilder private var resourcePackSections: some View {
        section(
            title: "filter.behavior",
            items: categoryItems(viewModel.features),
            selectedItems: $selectedFeatures,
        )
        section(
            title: "filter.resolutions",
            items: categoryItems(viewModel.resolutions),
            selectedItems: $selectedResolutions,
        )
    }

    @ViewBuilder private var shaderSections: some View {
        if dataSource == .modrinth {
            section(
                title: "filter.behavior",
                items: categoryItems(viewModel.features),
                selectedItems: $selectedFeatures,
            )
            section(
                title: "filter.performance",
                items: categoryItems(viewModel.performanceImpacts),
                selectedItems: $selectedPerformanceImpacts,
            )
        }
    }

    private var serverMetaSection: some View {
        section(
            title: "filter.server.meta",
            items: categoryItems(viewModel.metas),
            selectedItems: $selectedCategories,
        )
    }

    private var serverGameplaySection: some View {
        section(
            title: "filter.server.gameplay",
            items: categoryItems(viewModel.plays),
            selectedItems: $selectedFeatures,
        )
    }

    private var serverFeaturesSection: some View {
        section(
            title: "filter.server.features",
            items: categoryItems(viewModel.serverFeatures),
            selectedItems: $selectedResolutions,
        )
    }

    private var serverCommunitySection: some View {
        section(
            title: "filter.server.community",
            items: categoryItems(viewModel.communitys),
            selectedItems: $selectedPerformanceImpacts,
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
