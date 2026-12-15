//
//  TrailingDownloadPercent.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// Pins a `NN%` label to the trailing edge of a title row, styled like `DownloadProgressRow`.
private struct TrailingDownloadPercentModifier: ViewModifier {
    let progress: Double?

    func body(content: Content) -> some View {
        HStack(spacing: 8) {
            content
            Spacer(minLength: 8)
            if let progress {
                Text(min(max(progress, 0), 1).formatted(.percent.precision(.fractionLength(0))))
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension View {
    /// Shows `progress` (0...1) at the row's trailing edge; `nil` keeps the original layout.
    func trailingDownloadPercent(_ progress: Double?) -> some View {
        modifier(TrailingDownloadPercentModifier(progress: progress))
    }
}
