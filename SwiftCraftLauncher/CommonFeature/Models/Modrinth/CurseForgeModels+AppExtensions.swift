//
//  CurseForgeModels+AppExtensions.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

extension CurseForgeClassId {
    /// The filesystem directory name corresponding to this content type.
    var directoryName: String {
        switch self {
        case .mods:
            return AppConstants.DirectoryNames.mods
        case .resourcePacks:
            return AppConstants.DirectoryNames.resourcepacks
        case .shaders:
            return AppConstants.DirectoryNames.shaderpacks
        case .datapacks:
            return AppConstants.DirectoryNames.datapacks
        case .modpacks:
            return "modpacks"
        }
    }
}

extension CurseForgeModDetail {
    /// The filesystem directory name derived from the content type.
    var directoryName: String {
        contentType?.directoryName ?? AppConstants.DirectoryNames.mods
    }
}
