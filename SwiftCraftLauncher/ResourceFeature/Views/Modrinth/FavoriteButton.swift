//
//  FavoriteButton.swift
//  ResourceFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// A button that toggles the favorite state of a Modrinth project.
struct FavoriteButton: View {
    @Environment(FavoriteStore.self)
    private var favoriteStore
    let projectId: String
    let query: String

    private var isFavorited: Bool {
        favoriteStore.isFavorite(id: projectId, type: query)
    }

    var body: some View {
        Button(action: toggleFavorite) {
            Image(systemName: isFavorited ? "heart.fill" : "heart")
                .font(.subheadline)
                .foregroundStyle(isFavorited ? Color.accentColor : Color.secondary)
                .frame(width: 16, height: 16)
        }
        .buttonStyle(.plain)
        .applyReplaceTransition()
    }

    private func toggleFavorite() {
        Task {
            if isFavorited {
                try? await favoriteStore.removeFavorite(id: projectId, type: query)
            } else {
                try? await favoriteStore.addFavorite(id: projectId, type: query)
            }
        }
    }
}
