//
//  DownloadProgressRow.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

// A row displaying download progress with title, progress bar, and file count.
import SwiftUI

struct DownloadProgressRow: View {
    let title: String
    let progress: Double
    let currentFile: String
    let completed: Int
    let total: Int
    let version: String?

    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text(title)
                    .font(.headline)
                if let version, !version.isEmpty {
                    Text(version)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Text(progressPercentText)
                    .font(.headline)
                    .foregroundColor(.secondary)
            }
            ProgressView(value: progress).animation(
                .easeOut(duration: 0.5),
                value: progress,
            )
            HStack {
                Text(
                    String(
                        format: "download.current.file".localized(),
                        currentFile,
                    ),
                )
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(1)
                Spacer()
                Text(
                    String(
                        format: "download.files".localized(),
                        completed,
                        total,
                    ),
                )
                .font(.caption)
                .foregroundColor(.secondary)
            }
        }
    }

    private var progressPercentText: String {
        let clampedProgress = min(max(progress, 0), 1)
        return clampedProgress.formatted(.percent.precision(.fractionLength(0)))
    }
}

/// A form section wrapping a download progress row.
struct DownloadProgressFormSection: View {
    let title: String
    let phase: InstallProgressReporter.PhaseProgress
    var version: String? = nil

    var body: some View {
        FormSection {
            DownloadProgressRow(
                title: title,
                progress: phase.progress,
                currentFile: phase.currentFile,
                completed: phase.completed,
                total: phase.total,
                version: version,
            )
        }
    }
}
