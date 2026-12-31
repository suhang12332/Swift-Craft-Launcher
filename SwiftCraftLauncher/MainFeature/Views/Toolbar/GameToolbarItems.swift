//
//  GameToolbarItems.swift
//  MainFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// Composes the detail toolbar layout for a selected game, combining filter menus and action buttons.
struct GameToolbarItems: View {
    let game: GameVersionInfo

    @Environment(ResourceFilterState.self)
    private var filterState
    @Environment(ResourceDetailState.self)
    private var detailState

    var body: some View {
        ResourceFilterMenus.resourcesTypeMenu(detailState: detailState)
        ResourceFilterMenus.resourcesMenu(currentGame: game, detailState: detailState)
        if detailState.gameType {
            GameTypeFilterMenus()
        } else {
            if !game.isVanilla {
                ResourceFilterMenus.localResourceFilterMenu(filterState: filterState)
            }
        }

        if detailState.supportsMultiSelect {
            ResourceMultiSelectToolbarItems()
        }

        Spacer()

        GameActionButtons(game: game)
    }
}
