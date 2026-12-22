//
//  JavaDownloadProgressWindow.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

// A window displaying Java runtime download progress and status.
import SwiftUI

struct JavaDownloadProgressWindow: View {
    @Environment(DIContainer.self)
    private var container
    let downloadState: JavaDownloadState
    @Environment(\.dismiss)
    private var dismiss

    var body: some View {
        VStack(spacing: 16) {
            if downloadState.isDownloading {
                DownloadItemView(
                    title: downloadState.version,
                    downloadState: downloadState,
                )
            }
        }
        .padding()
        .padding(.horizontal, 6)
        .frame(width: AuxiliaryWindowID.javaDownload.configuration.size.width)
        .onAppear {
            container.system.javaDownloadManager.setDismissCallback {
                dismiss()
            }
        }
    }
}

/// A single download item row with app icon and progress.
private struct DownloadItemView: View {
    @Environment(DIContainer.self)
    private var container
    let title: String
    let downloadState: JavaDownloadState

    var body: some View {
        HStack(spacing: 16) {
            AppIconView()

            VStack(alignment: .leading) {
                Text(title)
                    .font(.headline)

                ProgressView(value: downloadState.progress)
                    .progressViewStyle(LinearProgressViewStyle())

                DownloadFooterView(
                    downloadState: downloadState,
                    onCancel: {
                        container.system.javaDownloadManager.cancelDownload()
                    },
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// The bottom action bar with progress and the cancel button.
private struct DownloadFooterView: View {
    let downloadState: JavaDownloadState
    let onCancel: () -> Void

    var body: some View {
        HStack {
            Text("\(Int(downloadState.progress * 100))%")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .monospacedDigit()

            Spacer()

            Button("common.cancel".localized()) {
                onCancel()
            }
            .keyboardShortcut(.cancelAction)
        }
    }
}
