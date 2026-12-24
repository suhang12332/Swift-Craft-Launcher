//
//  ModrinthProjectIconView.swift
//  ResourceFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// A unified icon view for Modrinth projects and servers.
///
/// Handles remote loading, placeholders, sizing and clipping so every project
/// icon stays visually consistent.
struct ModrinthProjectIconView: View {
    let url: URL?
    var size: CGFloat = ModrinthConstants.UIConstants.iconSize
    /// Symbol shown when `url` is `nil`.
    var missingSymbol: String?
    /// Symbol shown when remote loading fails.
    var failureSymbol: String = "questionmark.circle"

    var body: some View {
        if let url {
            AsyncImage(url: url) { phase in
                switch phase {
                case let .success(image):
                    image
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                case .failure:
                    ModrinthDetailCardPlaceholderIcon(sfSymbol: failureSymbol, size: size)
                default:
                    ModrinthDetailCardPlaceholderIcon(size: size)
                }
            }
            .removeURLCacheOnDisappear(for: url)
            .frame(width: size, height: size)
            .clipShape(.rect(cornerRadius: ModrinthConstants.UIConstants.cornerRadius))
            .clipped()
        } else {
            ModrinthDetailCardPlaceholderIcon(sfSymbol: missingSymbol, size: size)
        }
    }
}
