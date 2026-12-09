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

    private var iconFileURL: URL? {
        GameIconURLResolver.fileURL(iconPath: game.gameIcon, profileDirectory: profileDir)
    }

    /// The icon URL with a cache-busting query parameter derived from `refreshTrigger`.
    private var iconURL: URL {
        guard let baseURL = iconFileURL else { return profileDir }
        return GameIconURLResolver.cacheBustedURL(baseURL: baseURL, refreshTrigger: refreshTrigger)
    }

    var body: some View {
        Group {
            if iconFileURL != nil {
                AsyncImage(url: iconURL) { phase in
                    switch phase {
                    case .empty:
                        ProgressView().controlSize(.mini)
                    case let .success(image):
                        image
                            .resizable()
                            .interpolation(.none)
                            .scaledToFit()
                            .frame(width: 16, height: 16)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                    case .failure:
                        iconPlaceholder
                    @unknown default:
                        EmptyView()
                    }
                }
                .onDisappear {
                    URLCache.shared.removeCachedResponse(
                        for: URLRequest(url: iconURL),
                    )
                }
            } else {
                iconPlaceholder
            }
        }
        .frame(width: 20, height: 20, alignment: .center)
    }

    private var profileDir: URL {
        AppPaths.profileDirectory(gameName: game.gameName)
    }

    private var iconPlaceholder: some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(Color.secondary.opacity(0.12))
            .overlay {
                Image(systemName: "photo.badge.plus")
                    .symbolRenderingMode(.multicolor)
                    .symbolVariant(.none)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            .frame(width: 16, height: 16)
    }
}
