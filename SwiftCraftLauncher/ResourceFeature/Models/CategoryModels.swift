//
//  CategoryModels.swift
//  ResourceFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Project type string constants used for categorization.
enum ProjectType {
    static let modpack = "modpack"
    static let mod = "mod"
    static let datapack = "datapack"
    static let resourcepack = "resourcepack"
    static let shader = "shader"
    static let minecraftJavaServer = "minecraft_java_server"
}

/// Category header string constants for grouping filter categories.
enum CategoryHeader {
    static let categories = "categories"
    static let features = "features"
    static let resolutions = "resolutions"
    static let performanceImpact = "performance impact"
    static let minecraftServerMeta = "minecraft_server_meta"
    static let minecraftServerGameplay = "minecraft_server_gameplay"
    static let minecraftServerFeatures = "minecraft_server_features"
    static let minecraftServerCommunity = "minecraft_server_community"
}
