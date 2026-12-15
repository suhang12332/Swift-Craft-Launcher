//
//  WindowID.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import CoreGraphics
import SwiftUI

/// Identifies the main application window.
enum AppWindowID: String {
    case main
}

/// Identifies auxiliary windows with their display properties.
enum AuxiliaryWindowID: String, Identifiable, Hashable, Codable, CaseIterable {
    case contributors
    case acknowledgements
    case javaDownload
    case skinPreview
    case failedResources

    /// Per-window display and sizing configuration.
    struct Configuration {
        let titleKey: String
        let size: CGSize
        var sizesHeightToContent = false
    }

    var id: String { rawValue }

    var configuration: Configuration {
        switch self {
        case .contributors:
            .init(titleKey: "about.contributors", size: CGSize(width: 280, height: 600))
        case .acknowledgements:
            .init(titleKey: "about.acknowledgements", size: CGSize(width: 280, height: 600))
        case .javaDownload:
            .init(
                titleKey: "global_resource.download",
                size: CGSize(width: 400, height: 110),
                sizesHeightToContent: true,
            )
        case .skinPreview:
            .init(titleKey: "skin.preview", size: CGSize(width: 1200, height: 800))
        case .failedResources:
            .init(
                titleKey: "modpack.failed_resources.title",
                size: CGSize(width: 460, height: 200),
                sizesHeightToContent: true,
            )
        }
    }
}
