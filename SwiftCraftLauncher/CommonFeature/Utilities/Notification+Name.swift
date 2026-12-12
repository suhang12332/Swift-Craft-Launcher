//
//  Notification+Name.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Centralized notification name definitions for the application.
extension Notification.Name {
    static let localResourceChanged = Notification.Name("SwiftCraftLauncher.LocalResourceChanged")
}

extension Notification {
    func matchesResource(gameName: String, query: String) -> Bool {
        guard userInfo?["gameName"] as? String == gameName else { return false }
        guard let folder = userInfo?["folder"] as? String else {
            return query.lowercased() == ResourceType.minecraftJavaServer.rawValue
        }
        return ResourceType(from: query)?.folderName == folder
    }
}
