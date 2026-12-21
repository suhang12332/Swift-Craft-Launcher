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
                    title: downloadState.version,
                    status: .error,
                    downloadState: downloadState,
                )
            } else if downloadState.isDownloading {
                DownloadItemView(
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
    let title: String
    let status: DownloadStatus
    let downloadState: JavaDownloadState?

    var body: some View {
        HStack(spacing: 16) {
            if let appIcon = NSApplication.shared.applicationIconImage {
                Image(nsImage: appIcon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 42, height: 42)
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(title)
                        .font(.headline)
                    Spacer()
                    Text("\(Int((downloadState?.progress ?? 0) * 100))%")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                if case let .downloading(progress) = status {
                    VStack(alignment: .leading, spacing: 2) {
                        ProgressView(value: progress)
                            .progressViewStyle(LinearProgressViewStyle())
                    }
                }
            }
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
    case error
}
