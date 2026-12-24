//
//  AddOrDeleteResourceButton.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

// A button that manages adding, deleting, updating, and toggling resource installation state.
import Foundation
import SwiftUI

struct AddOrDeleteResourceButton: View {
    var project: ModrinthProject
    let gameInfo: GameVersionInfo?
    let query: String
    let type: Bool
    let scannedDetailIds: Set<String>
    @Environment(GameRepository.self)
    private var gameRepository
    @Environment(PlayerListViewModel.self)
    private var playerListViewModel
    @Binding var isResourceDisabled: Bool
    let selectedItem: SidebarItem

    @State private var viewModel: AddOrDeleteResourceButtonViewModel
    @State private var serverToEdit: ServerAddress?

    init(
        project: ModrinthProject,
        checker: ResourceInstallationChecker,
        gameInfo: GameVersionInfo?,
        query: String,
        type: Bool,
        selectedItem: SidebarItem,
        scannedDetailIds: Set<String> = [],
        isResourceDisabled: Binding<Bool> = .constant(false),
        onToggleDisableState: ((String, String) -> Void)? = nil,
    ) {
        self.project = project
        self.gameInfo = gameInfo
        self.query = query
        self.type = type
        self.selectedItem = selectedItem
        self.scannedDetailIds = scannedDetailIds
        _isResourceDisabled = isResourceDisabled

        _viewModel = State(
            wrappedValue: AddOrDeleteResourceButtonViewModel(
                project: project,
                loadCandidateKeys: checker.candidateKeys,
                gameInfo: gameInfo,
                query: query,
                type: type,
                onToggleDisableState: onToggleDisableState,
            ) { isResourceDisabled.wrappedValue = $0 },
        )
    }

    private var isServer: Bool {
        query.lowercased() == ResourceType.minecraftJavaServer.rawValue
    }

    var body: some View {
        Group {
            if !type {
                ResourceActionMenu(
                    isUpdateAvailable: !isServer && viewModel.addButtonState == .update && !isResourceDisabled,
                    isUpdateLoading: viewModel.isUpdateButtonLoading,
                    isDisabled: viewModel.isDisabled,
                    isBusy: viewModel.addButtonState == .loading,
                    canEditServer: isServer,
                    onMenuOpen: viewModel.checkForUpdate,
                    onEdit: { serverToEdit = project.serverAddress },
                    onUpdate: viewModel.handleUpdateTap,
                    onToggleDisabled: viewModel.toggleDisableState,
                    onDelete: viewModel.requestDeletion,
                )
                .sheet(item: $serverToEdit) { server in
                    ServerAddressEditView(
                        server: server,
                        gameName: gameInfo?.gameName ?? "",
                        serverInfo: project.serverInfo,
                    )
                }
            } else {
                ResourcePrimaryActionButton(
                    addButtonState: viewModel.addButtonState,
                    isDisabled: viewModel.addButtonState == .loading
                        || viewModel.addButtonState == .installed,
                    onTap: { viewModel.handlePrimaryTap(selectedItem: selectedItem) },
                    query: query,
                )
            }
        }
        .onAppear {
            viewModel.setDependencies(
                gameRepository: gameRepository,
                playerListViewModel: playerListViewModel,
            )
            viewModel.onAppear(selectedItem: selectedItem, scannedDetailIds: scannedDetailIds)
        }
        .onChange(of: scannedDetailIds) { _, hashes in
            guard type else { return }
            viewModel.updateButtonState(selectedItem: selectedItem, scannedDetailIds: hashes)
        }
        .onDisappear {
            viewModel.cancelInstallationCheck()
        }
        .modifier(
            AddOrDeleteResourceButtonOverlays(
                viewModel: viewModel,
                project: project,
                gameInfo: gameInfo,
                query: query,
            ),
        )
    }
}
