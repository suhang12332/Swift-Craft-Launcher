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
            if downloadState.hasError {
                DownloadItemView(
                    icon: "xmark.circle",
                    title: downloadState.version,
                    status: .error,
                    downloadState: downloadState,
                )
            } else if downloadState.isDownloading {
                DownloadItemView(
                    icon: "arrowshape.down.circle",
                    title: downloadState.version,
                    status: .downloading(progress: downloadState.progress),
                    downloadState: downloadState,
                )
            }

            DownloadFooterView(
                downloadState: downloadState,
                onCancel: {
                    container.system.javaDownloadManager.cancelDownload()
                },
                onRetry: {
                    container.system.javaDownloadManager.retryDownload()
                },
            )
        }
        .padding()
        .frame(width: AuxiliaryWindowID.javaDownload.defaultSize.width, height: AuxiliaryWindowID.javaDownload.defaultSize.height)
        .onAppear {
            container.system.javaDownloadManager.setDismissCallback {
                dismiss()
            }
        }
    }
}

/// A single download item row with icon and progress.
private struct DownloadItemView: View {
    let icon: String
    let title: String
    let status: DownloadStatus
    let downloadState: JavaDownloadState?

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Image(systemName: icon)
                    .resizable()
                    .foregroundColor(.accentColor)
                    .scaledToFit()
                    .frame(width: 42, height: 42)
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(title)
                        .font(.headline)
                        .foregroundColor(.primary)
                    Spacer()
                    Text("\(Int((downloadState?.progress ?? 0) * 100))%")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                if case let .downloading(progress) = status {
                    VStack(alignment: .leading, spacing: 2) {
                        ProgressView(value: progress)
                            .progressViewStyle(LinearProgressViewStyle())
                    }
                }
            }
            .padding(.leading, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// The bottom action bar with cancel and download/retry buttons.
private struct DownloadFooterView: View {
    let downloadState: JavaDownloadState
    let onCancel: () -> Void
    let onRetry: () -> Void

    var body: some View {
        HStack {
            Button("common.cancel".localized()) {
                onCancel()
            }
            .keyboardShortcut(.cancelAction)

            Spacer()

            Button {
                onRetry()
            } label: {
                HStack {
                    if downloadState.isDownloading {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Text(downloadState.hasError ? "addplayer.auth.retry".localized() : "global_resource.download".localized())
                    }
                }
            }
            .keyboardShortcut(.defaultAction)
            .disabled(downloadState.isDownloading || downloadState.version.isEmpty)
        }
    }
}

/// Represents the current state of a download operation.
enum DownloadStatus {
    case downloading(progress: Double)
    case completed
    case error
    case cancelled
}
