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
        .clipShape(.rect(cornerRadius: ModrinthConstants.UIConstants.cornerRadius))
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
    let selectedItem: SidebarItem
    /// Callback for local resource enable/disable state changes.
    var onToggleDisableState: ((String, String) -> Void)?
    let scannedDetailIds: Set<String> // detail IDs from the parent for fast lookup
    var isSelected: Bool = false
    /// True when the project is still being checked or is already installed, so it cannot be selected.
    var isUnavailable: Bool = false
    @State private var isResourceDisabled: Bool = false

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

    nonisolated static func usesPlaceholderIcon(projectId: String) -> Bool {
        projectId.hasPrefix("local_") || projectId.hasPrefix("file_")
    }

    nonisolated static func showsServerPopulationInfo(query: String, isServer: Bool) -> Bool {
        query == ResourceType.minecraftJavaServer.rawValue && !isServer
    }

    @ViewBuilder private var iconView: some View {
        if Self.usesPlaceholderIcon(projectId: project.projectId) {
            ModrinthProjectIconView(url: nil, missingSymbol: "questionmark.circle")
        } else {
            ModrinthProjectIconView(url: CommonUtil.iconURL(from: project.iconUrl))
        }
    }

    private var titleView: some View {
        HStack(spacing: 4) {
            Text(project.title)
                .font(.headline)
                .lineLimit(1)
            if type {
                Text("by \(project.author)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            if !type, let fileName = project.fileName {
                Text(Self.displayFileName(fileName, query: query))
                    .font(.subheadline)
                    .bold()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    nonisolated static func displayFileName(_ raw: String, query: String) -> String {
        guard query == ResourceType.minecraftJavaServer.rawValue else { return raw }
        let parsed = CommonUtil.parseMinecraftJavaServerInfo(from: raw)
        return parsed.address.isEmpty ? raw : parsed.address
    }

    private var descriptionView: some View {
        Text(project.description)
            .font(.subheadline)
            .lineLimit(ModrinthConstants.UIConstants.descriptionLineLimit)
            .foregroundStyle(.secondary)
    }

    private var tagsView: some View {
        ModrinthTagsView(tags: project.displayCategories)
    }

    private var infoView: some View {
        let checker = ResourceInstallationChecker(
            project: project,
            resourceType: query,
            selectedVersions: selectedVersions,
            selectedLoaders: selectedLoaders,
            gameInfo: gameInfo,
        )
        return VStack(alignment: .trailing, spacing: ModrinthConstants.UIConstants.spacing) {
            if Self.showsServerPopulationInfo(query: query, isServer: type) {
                maxPlayersInfoView
                onlinePlayersInfoView
            } else {
                downloadInfoView
                followerInfoView
            }
            if isSelected, !isUnavailable {
                Toggle(isOn: .constant(true)) {
                    EmptyView()
                }
                .toggleStyle(.checkbox)
                .controlSize(.small)
                .labelsHidden()
                .allowsHitTesting(false)
            } else {
                HStack(spacing: 6) {
                    if type {
                        FavoriteButton(
                            projectId: project.projectId,
                            query: query,
                        )
                    }
                    AddOrDeleteResourceButton(
                        project: project,
                        checker: checker,
                        gameInfo: gameInfo,
                        query: query,
                        type: type,
                        selectedItem: selectedItem,
                        scannedDetailIds: scannedDetailIds,
                        isResourceDisabled: $isResourceDisabled,
                        onToggleDisableState: onToggleDisableState,
                    )
                    .id(checker)
                }
            }
        }
    }

    private var onlinePlayersInfoView: some View {
        ModrinthDetailCardInfoRowView(
            icon: "person.fill",
            text: project.onlinePlayersText,
            iconColor: .secondary,
        )
    }

    private var maxPlayersInfoView: some View {
        ModrinthDetailCardInfoRowView(
            icon: "person.2.fill",
            text: project.maxPlayersText,
            iconColor: .secondary,
        )
    }

    private var downloadInfoView: some View {
        ModrinthDetailCardInfoRowView(
            icon: "arrow.down.circle",
            text: ModrinthProject.formatNumber(project.downloads),
        )
    }

    private var followerInfoView: some View {
        ModrinthDetailCardInfoRowView(
            icon: "star",
            text: ModrinthProject.formatNumber(project.follows),
        )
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
            .clipShape(.rect(cornerRadius: ModrinthConstants.UIConstants.tagCornerRadius))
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
                .foregroundStyle(iconColor ?? Color.primary)
            Text(text)
        }
        .font(font)
        .foregroundStyle(.secondary)
    }
}
