//
//  GameVersionInfo+Icon.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

extension GameVersionInfo {
    /// The game's profile directory.
    var profileDirectory: URL {
        AppPaths.profileDirectory(gameName: gameName)
    }

    /// The URL of the game icon inside the profile directory, if configured.
    var iconFileURL: URL? {
        GameIconURLResolver.fileURL(iconPath: gameIcon, profileDirectory: profileDirectory)
    }
}
