//
//  ResourceToolbarItems.swift
//  MainFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

// Toolbar items displayed when a resource or project is selected.
//
// Provides navigation (back), installation, and browser-open actions,
// or falls back to a data-source filter menu when no selection is active.

import SwiftUI

struct ResourceToolbarItems: View {
    @Environment(\.controlActiveState)
    private var controlActiveState
    @Environment(\.openURL)
    private var openURL
    @Environment(ResourceFilterState.self)
    private var filterState
    @Environment(ResourceDetailState.self)
    private var detailState
    @Environment(GameRepository.self)
    private var gameRepository
    @Environment(DIContainer.self)
    private var container
    @Environment(PlayerListViewModel.self)
    private var playerListViewModel
    @State private var isPreparingInstall = false

    /// Opens the project page for the currently loaded resource in the default browser.
    private func openCurrentResourceInBrowser() {
        guard let slug = detailState.loadedProjectDetail?.slug,
              let id = detailState.loadedProjectDetail?.id else { return }
        let projectIdentifier = ProjectIdentifier(id)
        let useCurseForge = detailState.gameId != nil
            ? projectIdentifier.isCurseForge
            : filterState.dataSource == .curseforge
        let baseURL = useCurseForge
            ? URLConfig.API.CurseForge.webProjectURL(projectType: detailState.gameResourcesType)
            : URLConfig.API.Modrinth.webProjectBase
        guard let url = URL(string: baseURL + slug) else { return }
        openURL(url)
    }

    /// Loads the full project detail and presents the install sheet.
    private func openInstallSheet() -> Task<Void, Never> {
        let projectId = detailState.selectedProjectId
        let resourceType = detailState.gameResourcesType

        return Task {
            guard let projectId else { return }

            if resourceType == ResourceType.modpack.rawValue {
                guard let detail = await ResourceDetailLoader.loadModPackDetail(
                    projectId: projectId,
                ) else {
                    return
                }
                await MainActor.run {
                    applyProjectDetail(
                        detail: detail,
                        projectType: ResourceType.modpack.rawValue,
                        versions: [],
                        clientSide: "",
                        serverSide: "",
                    )
                }
            } else {
                guard let result = await ResourceDetailLoader.loadProjectDetail(
                    projectId: projectId,
                    gameRepository: gameRepository,
                    resourceType: resourceType,
                ) else {
                    return
                }
                await MainActor.run {
                    applyProjectDetail(
                        detail: result.detail,
                        compatibleGames: result.compatibleGames,
                        projectType: result.detail.projectType,
                        versions: result.detail.versions,
                        clientSide: result.detail.clientSide,
                        serverSide: result.detail.serverSide,
                    )
                }
            }
        }
    }

    /// Populates the detail state with loaded project information and shows the install sheet.
    private func applyProjectDetail(
        detail: ModrinthProjectDetail,
        compatibleGames: [GameVersionInfo]? = nil,
        projectType: String,
        versions: [String],
        clientSide: String,
        serverSide: String,
    ) {
        detailState.currentProject = ModrinthProject(
            projectId: detail.id,
            projectType: projectType,
            slug: detail.slug,
            author: "",
            title: detail.title,
            description: detail.description,
            categories: detail.categories,
            displayCategories: [],
            versions: versions,
            downloads: detail.downloads,
            follows: detail.followers,
            iconUrl: detail.iconUrl,
            license: detail.license?.url ?? "",
            clientSide: clientSide,
            serverSide: serverSide,
            fileName: nil,
        )
        detailState.loadedProjectDetail = detail
        if let compatibleGames {
            detailState.compatibleGames = compatibleGames
        }
        detailState.showInstallSheet = true
    }

    var body: some View {
        @Bindable var detailState = detailState
        if detailState.selectedProjectId != nil {
            Button {
                if let id = detailState.gameId {
                    detailState.selectedItem = .game(id)
                } else {
                    detailState.selectedProjectId = nil
                    filterState.selectedTab = 0
                }
            } label: {
                Label("return".localized(), systemImage: "chevron.backward")
            }
            .help("return".localized())
            .id(controlActiveState)
            Spacer()
            Button {
                if detailState.gameResourcesType == ResourceType.modpack.rawValue,
                   playerListViewModel.currentPlayer == nil {
                    container.ui.gameDialogsPresenter.installAlert = .noPlayer
                } else {
                    isPreparingInstall = true
                    let task = openInstallSheet()
                    Task { @MainActor in
                        defer { isPreparingInstall = false }
                        await task.value
                    }
                }
            } label: {
                if isPreparingInstall {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Label("resource.add".localized(), systemImage: "arrow.down.circle")
                }
            }
            .help("resource.add".localized())
            .disabled(isPreparingInstall)
            .sheet(isPresented: $detailState.showInstallSheet) {
                if let detail = detailState.loadedProjectDetail {
                    if detailState.gameResourcesType == ResourceType.modpack.rawValue {
                        GameFormView(
                            initialMode: .modPack(.project(
                                projectId: detail.id,
                                preloadedDetail: detail,
                            )),
                        )
                    } else if let project = detailState.currentProject {
                        GlobalResourceSheet(
                            project: project,
                            resourceType: detailState.gameResourcesType,
                            isPresented: $detailState.showInstallSheet,
                            preloadedDetail: detail,
                            preloadedCompatibleGames: detailState.compatibleGames,
                        )
                    }
                }
            }
            .onChange(of: detailState.showInstallSheet) { _, newValue in
                if !newValue {
                    detailState.compatibleGames = []
                }
            }
            Button {
                openCurrentResourceInBrowser()
            } label: {
                Label("common.browser".localized(), systemImage: "safari")
            }
            .id(controlActiveState)
            .help("resource.open_in_browser".localized())
        } else {
            if detailState.gameType {
                ResourceFilterMenus.dataSourceMenu(filterState: filterState)
                    .disabled(
                        detailState.gameResourcesType == ResourceType.minecraftJavaServer.rawValue,
                    )
                    .id(controlActiveState)
                ResourceFilterMenus.favoritesFilterButton(filterState: filterState)
                    .id(controlActiveState)
            }
        }
    }
}
