//
//  SidebarItem.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// An item displayed in the sidebar navigation.
public enum SidebarItem: Hashable, Identifiable {
    /// The high-level kind of a sidebar item, without its associated value.
    public enum Kind {
        case game
        case resource
    }

    case game(String)
    case resource(ResourceType)

    /// The high-level kind of this item.
    public var kind: Kind {
        switch self {
        case .game:
            return .game
        case .resource:
            return .resource
        }
    }

    /// The unique identifier for this sidebar item.
    public var id: String {
        switch self {
        case let .game(gameId):
            return "game_\(gameId)"
        case let .resource(type):
            return "resource_\(type.rawValue)"
        }
    }

    /// The display title for this sidebar item.
    public var title: String {
        switch self {
        case let .game(gameId):
            return gameId
        case let .resource(type):
            return type.localizedName
        }
    }
}
