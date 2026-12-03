//
//  ModrinthDetailCardView.swift
//  ResourceFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import SwiftUI

/// A layout container for a Modrinth project detail card.
///
/// The builders run once in `init` and the resulting views are stored by value, like `HStack`.
/// Storing the builder closures instead would keep a copy of the caller's whole view struct
/// alive per closure, per row, for as long as the row's data stays in a `List`.
struct ModrinthDetailCardLayout<Icon: View, Title: View, Description: View, Tags: View, Trailing: View>: View {
    var contentOpacity: CGFloat
    private let icon: Icon
    private let title: Title
    private let description: Description
    private let tags: Tags
    private let trailing: Trailing

    init(
        contentOpacity: CGFloat = 1,
        @ViewBuilder icon: () -> Icon,
        @ViewBuilder title: () -> Title,
        @ViewBuilder description: () -> Description,
        @ViewBuilder tags: () -> Tags,
        @ViewBuilder trailing: () -> Trailing,
    ) {
        self.contentOpacity = contentOpacity
        self.icon = icon()
        self.title = title()
        self.description = description()
        self.tags = tags()
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: ModrinthConstants.UIConstants.contentSpacing) {
            Group {
                icon
                VStack(alignment: .leading, spacing: ModrinthConstants.UIConstants.spacing) {
                    title
                    description
                    tags
                }
            }
            .opacity(contentOpacity)
            Spacer(minLength: 8)
            trailing
        }
        .frame(maxWidth: .infinity)
    }
}

/// A placeholder icon used when the project icon is not available.
struct ModrinthDetailCardPlaceholderIcon: View {
    var sfSymbol: String?
    var size: CGFloat = ModrinthConstants.UIConstants.iconSize

    var body: some View {
        ZStack {
            Color.gray.opacity(0.2)
            if let sfSymbol {
                Image(systemName: sfSymbol)
                    .font(.system(size: size * 0.4))
                    .foregroundStyle(.secondary)
            } else {
                ProgressView()
                    .controlSize(.small)
            }
        }
        .frame(width: size, height: size)
        .cornerRadius(ModrinthConstants.UIConstants.cornerRadius)
    }
}

/// Displays a single Modrinth project as a card in search results.
struct ModrinthDetailCardView: View {
    var project: ModrinthProject
    let selectedVersions: [String]
    let selectedLoaders: [String]
    let gameInfo: GameVersionInfo?
    let query: String
    let type: Bool // false = local, true = server
    @Binding var selectedItem: SidebarItem
    var onResourceChanged: (() -> Void)?
    /// Callback for local resource enable/disable state changes.
    var onLocalDisableStateChanged: ((ModrinthProject, Bool) -> Void)?
    /// Update callback: updates the current item's hash and list entry without a full scan. Parameters: (projectId, oldFileName, newFileName, newHash).
    var onResourceUpdated: ((String, String, String, String?) -> Void)?
    let scannedDetailIds: Set<String> // detail IDs from the parent for fast lookup
    /// Recorded after a successful install when the parent owns a scanned-ID set.
    var onScannedHashAdded: ((String) -> Void)?
    @State private var addButtonState: AddButtonState = .idle
    @State private var showDeleteAlert = false
    @State private var isResourceDisabled: Bool = false
    @Environment(GameRepository.self)
    private var gameRepository

    enum AddButtonState {
        case idle
        case loading
        case installed
        case update
    }

    var body: some View {
        ModrinthDetailCardLayout(
            contentOpacity: isResourceDisabled ? 0.5 : 1,
            icon: { iconView },
            title: { titleView },
            description: { descriptionView },
            tags: { tagsView },
            trailing: { infoView },
        )
        .onAppear {
            isResourceDisabled = ResourceEnableDisableManager.isDisabled(fileName: project.fileName)
        }
        .onChange(of: project.fileName) { _, newFileName in
            isResourceDisabled = ResourceEnableDisableManager.isDisabled(fileName: newFileName)
        }
    }

    @ViewBuilder private var iconView: some View {
        if project.projectId.hasPrefix("local_") || project.projectId.hasPrefix("file_") {
            ModrinthDetailCardPlaceholderIcon(sfSymbol: "questionmark.circle")
        } else if let iconURL = CommonUtil.iconURL(from: project.iconUrl) {
            AsyncImage(url: iconURL) { phase in
                switch phase {
                case let .success(image):
                    image
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                case .failure:
                    ModrinthDetailCardPlaceholderIcon(sfSymbol: "questionmark.circle")
                default:
                    ModrinthDetailCardPlaceholderIcon()
                }
            }
            .onDisappear {
                URLCache.shared.removeCachedResponse(for: URLRequest(url: iconURL))
            }
            .frame(
                width: ModrinthConstants.UIConstants.iconSize,
                height: ModrinthConstants.UIConstants.iconSize,
            )
            .cornerRadius(ModrinthConstants.UIConstants.cornerRadius)
            .clipped()
        } else {
            ModrinthDetailCardPlaceholderIcon()
        }
    }

    private var titleView: some View {
        HStack(spacing: 4) {
            Text(project.title)
                .font(.headline)
                .lineLimit(1)
            if type == true {
                Text("by \(project.author)")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            if type == false, let fileName = project.fileName {
                Text(displayFileName(fileName))
                    .font(.subheadline)
                    .bold()
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
        }
    }

    private func displayFileName(_ raw: String) -> String {
        guard query == ResourceType.minecraftJavaServer.rawValue else { return raw }
        let parsed = CommonUtil.parseMinecraftJavaServerInfo(from: raw)
        return parsed.address.isEmpty ? raw : parsed.address
    }

    private var descriptionView: some View {
        Text(project.description)
            .font(.subheadline)
            .lineLimit(ModrinthConstants.UIConstants.descriptionLineLimit)
            .foregroundColor(.secondary)
    }

    private var tagsView: some View {
        ModrinthTagsView(tags: project.displayCategories)
    }

    private var infoView: some View {
        VStack(alignment: .trailing, spacing: ModrinthConstants.UIConstants.spacing) {
            if query == ResourceType.minecraftJavaServer.rawValue,
               type == false {
                serverPlayersInfoView
            } else {
                downloadInfoView
                followerInfoView
            }
            HStack(spacing: 6) {
                if type {
                    FavoriteButton(
                        projectId: project.projectId,
                        query: query,
                    )
                }
                AddOrDeleteResourceButton(
                    project: project,
                    selectedVersions: selectedVersions,
                    selectedLoaders: selectedLoaders,
                    gameInfo: gameInfo,
                    query: query,
                    type: type,
                    selectedItem: $selectedItem,
                    onResourceChanged: onResourceChanged,
                    scannedDetailIds: scannedDetailIds,
                    onScannedHashAdded: onScannedHashAdded,
                    isResourceDisabled: $isResourceDisabled,
                    onResourceUpdated: onResourceUpdated,
                    onToggleDisableState: disableStateHandler,
                )
            }
        }
    }

    /// Captures only the callback and project, not the whole card, and is `nil` when nobody listens.
    private var disableStateHandler: ((Bool) -> Void)? {
        guard let onLocalDisableStateChanged else { return nil }
        let project = project
        return { isDisabled in onLocalDisableStateChanged(project, isDisabled) }
    }

    private var serverPlayersInfoView: some View {
        ModrinthDetailCardInfoRowView(
            icon: "person.2",
            text: project.playersText,
            iconColor: project.statusColor,
            font: .subheadline,
        )
    }

    private var downloadInfoView: some View {
        ModrinthDetailCardInfoRowView(
            icon: "arrow.down.circle",
            text: Self.formatNumber(project.downloads),
        )
    }

    private var followerInfoView: some View {
        ModrinthDetailCardInfoRowView(
            icon: "star",
            text: Self.formatNumber(project.follows),
        )
    }

    static func formatNumber(_ num: Int) -> String {
        if num >= 1_000_000 {
            return String(format: "%.1fM", Double(num) / 1_000_000)
        } else if num >= 1000 {
            return String(format: "%.1fk", Double(num) / 1000)
        } else {
            return "\(num)"
        }
    }
}

/// A tag chip for a Modrinth category.
struct ModrinthDetailCardTagView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption2)
            .padding(.horizontal, ModrinthConstants.UIConstants.tagHorizontalPadding)
            .padding(.vertical, ModrinthConstants.UIConstants.tagVerticalPadding)
            .background(Color.gray.opacity(0.15))
            .cornerRadius(ModrinthConstants.UIConstants.tagCornerRadius)
    }
}

/// A single info row with an icon and text.
struct ModrinthDetailCardInfoRowView: View {
    let icon: String
    let text: String
    var iconColor: Color?
    var font: Font

    init(icon: String, text: String, iconColor: Color? = nil, font: Font = .caption2) {
        self.icon = icon
        self.text = text
        self.iconColor = iconColor
        self.font = font
    }

    var body: some View {
        HStack(spacing: 2) {
            Image(systemName: icon)
                .imageScale(.small)
                .foregroundColor(iconColor)
            Text(text)
        }
        .font(font)
        .foregroundColor(.secondary)
    }
}
