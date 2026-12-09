//
//  DownloadProgressView.swift
//  ModPackFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// Displays download and installation progress for game core files, mod loader, and modpack.
struct DownloadProgressView: View {
    var gameInstaller: GameInstaller
    let modPackInstallState: ModPackInstallState
    let lastParsedIndexInfo: ModrinthIndexInfo?

    var body: some View {
        VStack(spacing: 24) {
            GameCoreDownloadProgressSections(gameInstaller: gameInstaller)
            modLoaderDownloadProgress
            modPackInstallProgress
        }
        .onAppear {
            markProgressVisibleIfInstalling()
        }
        .onChange(of: modPackInstallState.isInstalling) { _, isInstalling in
            guard isInstalling else { return }
            markProgressVisibleIfInstalling()
        }
    }

    @ViewBuilder private var modLoaderDownloadProgress: some View {
        if let indexInfo = lastParsedIndexInfo,
           let title = GameLoader.localizedTitle(for: indexInfo.loaderType) {
            DownloadProgressFormSection(
                title: title,
                phase: gameInstaller.progress.loader,
                version: indexInfo.loaderVersion,
            )
        }
    }

    @ViewBuilder private var modPackInstallProgress: some View {
        if modPackInstallState.isInstalling {
            ForEach(ModPackInstallPhase.allCases, id: \.rawValue) { phase in
                phaseProgressRow(phase)
            }
        }
    }

    @ViewBuilder
    private func phaseProgressRow(_ phase: ModPackInstallPhase) -> some View {
        let progress = modPackInstallState.phase(phase)
        if progress.total > 0 {
            FormSection {
                DownloadProgressRow(
                    title: phase.titleKey.localized(),
                    progress: progress.progress,
                    currentFile: progress.currentFile,
                    completed: progress.completed,
                    total: progress.total,
                    version: nil,
                )
            }
        }
    }

    private func markProgressVisibleIfInstalling() {
        guard modPackInstallState.isInstalling else { return }
        // Let the current view transaction finish before waking the install
        // pipeline, so the copy starts after the progress panel's first frame.
        DispatchQueue.main.async {
            guard modPackInstallState.isInstalling else { return }
            modPackInstallState.markProgressViewVisible()
        }
    }
}
