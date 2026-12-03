//
//  LitematicaSectionView.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

// Displays Litematica schematic files as chips that reveal the file in Finder.
import AppKit
import SwiftUI

struct LitematicaSectionView: View {
    let litematicaFiles: [LitematicaInfo]
    let isLoading: Bool

    var body: some View {
        GenericSectionView(
            title: GameOverviewItem.Kind.litematica.titleKey,
            items: litematicaFiles,
            isLoading: isLoading,
            iconName: GameOverviewItem.Kind.litematica.systemImage,
        ) { file in
            FilterChip(
                title: file.name,
                action: {
                    NSWorkspace.shared.activateFileViewerSelecting([file.path])
                },
                iconName: GameOverviewItem.Kind.litematica.systemImage,
                verticalPadding: 6,
                maxTextWidth: 150,
            )
        }
    }
}
