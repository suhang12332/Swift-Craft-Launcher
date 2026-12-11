//
//  DownloadingProgressView.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// A reusable view for displaying download progress with circular progress indicator.
struct DownloadingProgressView: View {
    let progress: Int64
    let totalSize: Int64
    let title: String
    let subtitle: String

    var body: some View {
        let fractionCompleted = totalSize > 0 ? Double(max(progress, 0)) / Double(totalSize) : 0

        VStack(spacing: 24) {
            ProgressView(value: fractionCompleted)
                .progressViewStyle(.circular)
                .controlSize(.extraLarge)

            Text(title)
                .font(.headline)
                .foregroundColor(.primary)

            Text(subtitle)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            let downloadedSize = ByteCountFormatter.string(fromByteCount: progress, countStyle: .file)
            let totalSuffix = totalSize > 0 ? " / " + ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file) : ""
            Text(downloadedSize + totalSuffix)
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .padding()
    }
}
