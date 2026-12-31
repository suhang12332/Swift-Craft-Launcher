//
//  ResourceInstallVersionSection.swift
//  ResourceFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// Version picker plus the optional dependency list shared by the resource install sheets.
struct ResourceInstallVersionSection: View {
    let project: ModrinthProject
    let resourceType: String
    let game: GameVersionInfo
    let showsDependencies: Bool
    /// Whether this section loads versions itself; pass `false` when the caller already loaded them.
    var loadsVersions: Bool = true
    @Bindable var viewModel: ResourceInstallViewModel

    var body: some View {
        VersionPickerForSheet(
            project: project,
            resourceType: resourceType,
            selectedGame: game,
            selectedVersion: $viewModel.selectedVersion,
            availableVersions: $viewModel.availableVersions,
            isLoading: $viewModel.isLoadingVersions,
            downloadProgress: viewModel.downloadProgress,
        ) { version in
            viewModel.onVersionChanged(version)
        }
        .task(id: game.id) {
            if loadsVersions {
                await viewModel.loadVersions(for: game)
            }
        }

        if showsDependencies,
           resourceType == ResourceType.mod.rawValue,
           !viewModel.dependencyState.dependencies.isEmpty {
            DependencySectionView(state: dependencyStateBinding)
        }
    }

    private var dependencyStateBinding: Binding<DependencyState> {
        Binding(
            get: { viewModel.dependencyState },
            set: { state in
                viewModel.dependencyState = state
                viewModel.dependencyStateDidChange()
            },
        )
    }
}
