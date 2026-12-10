//
//  GameLoader.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// A Minecraft mod loader type.
enum GameLoader: String, CaseIterable, Identifiable, Codable {
    case vanilla
    case fabric
    case forge
    case neoforge
    case quilt

    var id: String { rawValue }

    /// The display name shown in the UI.
    var displayName: String {
        switch self {
        case .vanilla: "vanilla"
        case .fabric: "fabric"
        case .forge: "forge"
        case .neoforge: "neoforge"
        case .quilt: "quilt"
        }
    }

    /// The capitalized name for user-facing messages (logs, errors).
    var labelName: String {
        switch self {
        case .vanilla: "Vanilla"
        case .fabric: "Fabric"
        case .forge: "Forge"
        case .neoforge: "NeoForge"
        case .quilt: "Quilt"
        }
    }

    /// The Modrinth loader identifier for vanilla (no mod loader).
    static let modrinthVanillaLoaderId = "minecraft"

    /// The Modrinth API loader identifier.
    var modrinthLoaderId: String {
        switch self {
        case .neoforge: "neo"
        default: displayName
        }
    }

    /// Whether the given loader name refers to vanilla, case-insensitively.
    static func isVanilla(_ loaderName: String) -> Bool {
        Self(rawValue: loaderName.lowercased()) == .vanilla
    }

    /// Returns the localized loader title for a loader identifier, if recognized.
    static func localizedTitle(for loaderType: String) -> String? {
        guard let loader = Self(rawValue: loaderType.lowercased()) else { return nil }
        switch loader {
        case .fabric: return "fabric.loader.title".localized()
        case .quilt: return "quilt.loader.title".localized()
        case .forge: return "forge.loader.title".localized()
        case .neoforge: return "neoforge.loader.title".localized()
        case .vanilla: return nil
        }
    }
}
