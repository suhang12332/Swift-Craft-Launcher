//
//  GameIconView.swift
//  MainFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

// Displays a game's icon with automatic cache-busting on refresh.

import SwiftUI

struct GameIconView: View {
    let game: GameVersionInfo
    let refreshTrigger: UUID

    /// Matches the default body font size used by sidebar SF Symbol icons.
    @ScaledMetric(relativeTo: .body)
    private var iconSize: CGFloat = 15

    /// The icon URL with a cache-busting query parameter derived from `refreshTrigger`.
    private var iconURL: URL {
        guard let baseURL = game.iconFileURL else { return game.profileDirectory }
        return GameIconURLResolver.cacheBustedURL(baseURL: baseURL, refreshTrigger: refreshTrigger)
    }

    var body: some View {
        Group {
            if game.iconFileURL != nil {
                DownsampledAsyncImage(url: iconURL, size: iconSize) { phase in
                    switch phase {
                    case .empty:
                        ProgressView().controlSize(.mini)
                    case let .success(image):
                        image
                            .resizable()
                            .interpolation(.none)
                            .scaledToFit()
                            .frame(width: iconSize, height: iconSize)
                            .clipShape(.rect(cornerRadius: 4))
                    case .failure:
                        iconPlaceholder
                    @unknown default:
                        EmptyView()
                    }
                }
            } else {
                iconPlaceholder
            }
        }
        .frame(width: 20, height: 20, alignment: .center)
    }

    private var iconPlaceholder: some View {
        RoundedRectangle.rect(cornerRadius: 4, style: .continuous)
            .fill(Color.secondary.opacity(0.12))
            .overlay {
                Image(systemName: "photo.badge.plus")
                    .symbolRenderingMode(.multicolor)
                    .symbolVariant(.none)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(width: iconSize, height: iconSize)
    }
}
