//
//  LitematicaModels.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Represents a Litematica schematic file.
struct LitematicaInfo: Identifiable, Equatable {
    let id: String
    let name: String
    let path: URL
    let createdDate: Date?

    /// Creates a Litematica info with the specified parameters.
    /// - Parameters:
    ///   - name: The display name of the schematic.
    ///   - path: The file URL of the schematic.
    ///   - createdDate: The creation date, if available.
    init(
        name: String,
        path: URL,
        createdDate: Date? = nil,
    ) {
        id = path.lastPathComponent
        self.name = name
        self.path = path
        self.createdDate = createdDate
    }
}
