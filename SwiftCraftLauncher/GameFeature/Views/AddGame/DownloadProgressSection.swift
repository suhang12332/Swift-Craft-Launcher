//
//  DownloadProgressSection.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

// Displays download progress for game core files and mod loaders.
import SwiftUI

struct DownloadProgressSection: View {
    var gameInstaller: GameInstaller
    let selectedModLoader: String

    init(
        gameInstaller: GameInstaller,
        selectedModLoader: String = GameLoader.vanilla.displayName,
    ) {
        self.gameInstaller = gameInstaller
        self.selectedModLoader = selectedModLoader
    }

    var body: some View {
        VStack(spacing: 24) {
            GameCoreDownloadProgressSections(gameInstaller: gameInstaller)
            modLoaderProgressView
        }
    }

    @ViewBuilder private var modLoaderProgressView: some View {
        if let title = GameLoader.localizedTitle(for: selectedModLoader) {
            DownloadProgressFormSection(
                title: title,
                phase: gameInstaller.progress.loader,
            )
        }
    }
}

/// The core and asset download rows shared by game creation and modpack installation.
struct GameCoreDownloadProgressSections: View {
    var gameInstaller: GameInstaller

    var body: some View {
        Group {
            DownloadProgressFormSection(
                title: "download.core.title".localized(),
                phase: gameInstaller.progress.core,
            )
            DownloadProgressFormSection(
                title: "download.resources.title".localized(),
                phase: gameInstaller.progress.resources,
            )
        }
    }
}
