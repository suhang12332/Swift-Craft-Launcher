//
//  ResourceButtonAlertType.swift
//  MainFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

// Alert types presented by resource action buttons.
import Foundation

enum ResourceButtonAlertType {
    case noGame
    case noCompatibleGame
    case noPlayer

    var title: String {
        switch self {
        case .noGame:
            return "no_local_game.title".localized()
        case .noCompatibleGame:
            return "global_resource.no_game_list".localized()
        case .noPlayer:
            return "sidebar.alert.no_player.title".localized()
        }
    }

    var message: String {
        switch self {
        case .noGame:
            return "no_local_game.message".localized()
        case .noCompatibleGame:
            return "global_resource.no_game_list.message".localized()
        case .noPlayer:
            return "sidebar.alert.no_player.message".localized()
        }
    }
}
