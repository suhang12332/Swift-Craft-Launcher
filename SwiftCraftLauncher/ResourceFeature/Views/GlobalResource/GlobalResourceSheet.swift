//
//  GlobalResourceSheet.swift
//  ResourceFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// A sheet for adding or downloading a project resource with version and dependency selection.
struct GlobalResourceSheet: View {
    let project: ModrinthProject
    let resourceType: String
    @Binding var isPresented: Bool
    let preloadedDetail: ModrinthProjectDetail?
    let preloadedCompatibleGames: [GameVersionInfo]

    @State private var viewModel: ResourceInstallViewModel

    init(
        project: ModrinthProject,
        resourceType: String,
        isPresented: Binding<Bool>,
        preloadedDetail: ModrinthProjectDetail?,
        preloadedCompatibleGames: GlobalInstallOptions,
    ) {
        self.project = project
        self.resourceType = resourceType
        _isPresented = isPresented
        self.preloadedDetail = preloadedDetail
        self.preloadedCompatibleGames = preloadedCompatibleGames.games
        _viewModel = State(
            wrappedValue: ResourceInstallViewModel(
                project: project,
                resourceType: resourceType,
                fixedGame: nil,
                modHashes: preloadedCompatibleGames.modHashes,
                configuration: .init(
                    hasCompatibleGames: !preloadedCompatibleGames.isEmpty,
                    dismissOnFailure: true,
                ),
            ),
        )
    }

    /// Sheet title that changes based on resource type and game selection.
    @ViewBuilder private var headerTitle: some View {
        let isServer = resourceType == ResourceType.minecraftJavaServer.rawValue

        if let game = viewModel.selectedGame {
            GameNameTitleText(
                formatKey: isServer ? "saveinfo.server.add_for_game" : "global_resource.add_for_game",
                gameName: game.gameName,
            )
        } else {
            Text((isServer ? "saveinfo.server.add" : "global_resource.add").localized())
        }
    }

    var body: some View {
        @Bindable var viewModel = viewModel
        return ResourceInstallSheetScaffold(
            viewModel: viewModel,
            isPresented: $isPresented,
            preloadedDetail: preloadedDetail,
            header: {
                headerTitle
            },
            content: {
                if let detail = preloadedDetail {
                    VStack {
                        ModrinthProjectTitleView(
                            projectDetail: detail,
                        ).padding(.bottom, 18)

                        Text("settings.game.tab".localized())
                            .font(.headline)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        CommonSheetGameBody(
                            compatibleGames: preloadedCompatibleGames,
                            selectedGame: $viewModel.selectedGame,
                        )
                        if let game = viewModel.selectedGame {
                            if resourceType != ResourceType.minecraftJavaServer.rawValue {
                                ResourceInstallVersionSection(
                                    project: project,
                                    resourceType: resourceType,
                                    game: game,
                                    showsDependencies: true,
                                    viewModel: viewModel,
                                )
                            }
                        }
                    }
                }
            },
        )
    }
}
