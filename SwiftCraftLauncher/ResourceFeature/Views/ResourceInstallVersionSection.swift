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
    @Bindable var viewModel: ResourceInstallViewModel

    var body: some View {
        VersionPickerForSheet(
            project: project,
            resourceType: resourceType,
            selectedGame: game,
            selectedVersion: $viewModel.selectedVersion,
            availableVersions: $viewModel.availableVersions,
            isLoading: $viewModel.isLoadingVersions,
            mainVersionId: $viewModel.mainVersionId,
            downloadProgress: viewModel.downloadProgress,
        ) { version in
            viewModel.onVersionChanged(version)
        }

        if showsDependencies,
           resourceType == ResourceType.mod.rawValue,
           !viewModel.dependencyState.dependencies.isEmpty {
            DependencySectionView(state: $viewModel.dependencyState)
        }
    }
}
