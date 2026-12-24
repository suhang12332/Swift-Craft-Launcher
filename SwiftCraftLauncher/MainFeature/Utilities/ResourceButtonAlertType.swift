//
//  ResourceButtonAlertType.swift
//  MainFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

/// Alert types presented by resource action buttons.
enum ResourceButtonAlertType {
    case noGame
    case noCompatibleGame
    case noPlayer

    fileprivate var keys: (title: String, message: String) {
        switch self {
        case .noGame:
            return ("no_local_game.title", "no_local_game.message")
        case .noCompatibleGame:
            return ("global_resource.no_game_list", "global_resource.no_game_list.message")
        case .noPlayer:
            return ("sidebar.alert.no_player.title", "sidebar.alert.no_player.message")
        }
    }
}

extension GlobalErrorHandler {
    /// Presents a resource action precondition warning as a popup.
    func presentResourcePrecondition(_ type: ResourceButtonAlertType) {
        let keys = type.keys
        handle(
            GlobalError.resource(i18nKey: keys.message, level: .popup)
                .withTitleKey(keys.title),
        )
    }
}
