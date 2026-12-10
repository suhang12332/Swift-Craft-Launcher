//
//  PlayerInfoSectionView.swift
//  PlayerFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import SwiftUI

/// Displays the current player's avatar, name, and skin model toggle.
struct PlayerInfoSectionView: View {
    let player: Player?
    @Binding var currentModel: PlayerSkinService.PublicSkinInfo.SkinModel

    var body: some View {
        VStack(spacing: 16) {
            if let player {
                VStack(spacing: 12) {
                    MinecraftSkinUtils(
                        type: player.isRemote ? .url : .asset,
                        src: player.avatarName,
                        size: 88,
                    )
                    Text(player.name).font(.title2.bold())

                    CommonMenuPicker(selection: $currentModel) {
                        Text("skin.classic".localized())
                            .tag(PlayerSkinService.PublicSkinInfo.SkinModel.classic)
                        Text("skin.slim".localized())
                            .tag(PlayerSkinService.PublicSkinInfo.SkinModel.slim)
                    }
                    .fixedSize()
                }
            } else {
                ContentUnavailableView(
                    "skin.no_player".localized(),
                    systemImage: "person",
                    description: Text("skin.add_player_first".localized()),
                )
            }
        }.frame(width: 280)
    }
}
