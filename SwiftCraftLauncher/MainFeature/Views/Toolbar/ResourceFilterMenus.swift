//
//  ResourceFilterMenus.swift
//  MainFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// Provides static menu builders for filtering resources in the detail toolbar.
@MainActor
enum ResourceFilterMenus {
    private static func resourceTypesForCurrentGame(currentGame: GameVersionInfo?) -> [String] {
        var types = [ResourceType.datapack.rawValue, ResourceType.resourcepack.rawValue, ResourceType.minecraftJavaServer.rawValue]
        if let game = currentGame, !game.isVanilla {
            types.insert(ResourceType.mod.rawValue, at: 0)
            types.insert(ResourceType.shader.rawValue, at: 2)
        }
        return types
    }

    private static func currentResourceTitle(detailState: ResourceDetailState) -> String {
        "resource.content.type.\(detailState.gameResourcesType)".localized()
    }

    private static func currentResourceTypeTitle(detailState: ResourceDetailState) -> String {
        detailState.gameType
            ? "resource.content.type.local".localized()
            : "resource.content.type.server".localized()
    }

    /// Toggles the resource content location between local and remote.
    static func resourcesTypeMenu(detailState: ResourceDetailState) -> some View {
        Button {
            detailState.gameType.toggle()
        } label: {
            Label(
                currentResourceTypeTitle(detailState: detailState),
                systemImage: detailState.gameType
                    ? "tray.and.arrow.down" : "icloud.and.arrow.down",
            )
            .applyReplaceTransition()
        }
        .help("resource.content.location.help".localized())
    }

    /// Displays a menu for selecting the active resource type (mod, datapack, resourcepack, or shader).
    static func resourcesMenu(currentGame: GameVersionInfo?, detailState: ResourceDetailState) -> some View {
        Menu {
            ForEach(resourceTypesForCurrentGame(currentGame: currentGame), id: \.self) { sort in
                Button("resource.content.type.\(sort)".localized()) {
                    detailState.gameResourcesType = sort
                }
            }
        } label: {
            Label(currentResourceTitle(detailState: detailState), systemImage: ResourceType(rawValue: detailState.gameResourcesType)?.systemImage ?? "folder")
                .applyReplaceTransition()
        }
        .help("sidebar.resources.title".localized())
    }

    /// Presents a menu for choosing between data sources such as Modrinth or CurseForge.
    static func dataSourceMenu(filterState: ResourceFilterState) -> some View {
        Menu {
            ForEach(DataSource.allCases, id: \.self) { source in
                Button(source.localizedName) {
                    filterState.dataSource = source
                }
            }
        } label: {
            Label(filterState.dataSource.displayName, systemImage: filterState.dataSource == .modrinth ? "m.square" : "c.square")
                .applyReplaceTransition()
        }
        .help(filterState.dataSource.displayName)
    }

    /// A toggle button for filtering between all resources and favorites only.
    static func favoritesFilterButton(filterState: ResourceFilterState) -> some View {
        Button {
            filterState.showFavoritesOnly.toggle()
        } label: {
            Label(
                filterState.showFavoritesOnly
                    ? "resource.local_filter.all".localized()
                    : "favorites.filter".localized(),
                systemImage: filterState.showFavoritesOnly ? "heart.fill" : "heart",
            )
            .applyReplaceTransition()
            .foregroundStyle(filterState.showFavoritesOnly ? .red : .secondary)
        }
        .help("favorites.filter".localized())
    }

    /// Provides a menu for filtering local resources by status, such as all or disabled.
    static func localResourceFilterMenu(filterState: ResourceFilterState) -> some View {
        Menu {
            ForEach(LocalResourceFilter.allCases) { filter in
                Button(filter.title) {
                    filterState.localResourceFilter = filter
                }
            }
        } label: {
            Label(filterState.localResourceFilter.title, systemImage: filterState.localResourceFilter.icon)
                .applyReplaceTransition()
        }
        .help(filterState.localResourceFilter.title)
    }
}

/// The data-source and favorites menus shown while browsing a game's remote resources.
///
/// Both the game toolbar and the resource toolbar show the same pair, disabled for servers.
struct GameTypeFilterMenus: View {
    @Environment(\.controlActiveState)
    private var controlActiveState
    @Environment(ResourceFilterState.self)
    private var filterState
    @Environment(ResourceDetailState.self)
    private var detailState

    var body: some View {
        ResourceFilterMenus.dataSourceMenu(filterState: filterState)
            .disabled(
                detailState.gameResourcesType == ResourceType.minecraftJavaServer.rawValue,
            )
            .id(controlActiveState)
        ResourceFilterMenus.favoritesFilterButton(filterState: filterState)
            .id(controlActiveState)
    }
}
