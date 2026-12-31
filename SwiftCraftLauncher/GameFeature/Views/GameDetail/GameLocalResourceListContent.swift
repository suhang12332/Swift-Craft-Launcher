//
//  GameLocalResourceListContent.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

// Displays a list of locally installed resources for a game.
import AppKit
import SwiftUI

struct GameLocalResourceListContent: View {
    let game: GameVersionInfo
    let query: String
    let viewModel: GameLocalResourceViewModel
    let rowFrameStore: ResourceRowFrameStore

    @Environment(ResourceDetailState.self)
    private var detailState

    @Binding var selectedItem: SidebarItem
    @Binding var selectedProjectId: String?

    var body: some View {
        let multiSelect = detailState.multiSelect
        let allowsMultiSelect = detailState.supportsMultiSelect
        let projects = viewModel.scannedResources.map { ModrinthProject.from(detail: $0) }
        let rowFrames = rowFrameStore
        let selectedProjectIdBinding = $selectedProjectId
        let selectedItemBinding = $selectedItem
        let onDragSelection: (String, CGPoint) -> Void = { anchorId, location in
            ResourceDragSelection.appendRange(
                anchorId: anchorId,
                location: location,
                projects: projects,
                frames: rowFrames.frames,
                unavailableIds: [],
                multiSelect: multiSelect,
            )
        }
        let onRowTap: (ModrinthProject) -> Void = { mod in
            let modifiers = NSEvent.modifierFlags
            if allowsMultiSelect, modifiers.contains(.command) {
                multiSelect.toggle(mod)
            } else if allowsMultiSelect, modifiers.contains(.shift) {
                ResourceDragSelection.handleShiftClick(
                    projectId: mod.projectId,
                    projects: projects,
                    unavailableIds: [],
                    multiSelect: multiSelect,
                )
            } else if query != ResourceType.minecraftJavaServer.rawValue,
                      !mod.projectId.hasPrefix("local_"),
                      !mod.projectId.hasPrefix("file_") {
                selectedProjectIdBinding.wrappedValue = mod.projectId
                if let type = ResourceType(rawValue: query) {
                    selectedItemBinding.wrappedValue = .resource(type)
                }
            }
        }
        ForEach(projects, id: \.projectId) { mod in
            ModrinthDetailCardView(
                project: mod,
                selectedVersions: [game.gameVersion],
                selectedLoaders: [game.modLoader],
                gameInfo: game,
                query: query,
                type: false,
                selectedItem: selectedItem,
                onToggleDisableState: viewModel.didToggleDisableState,
                scannedDetailIds: [],
                isSelected: allowsMultiSelect && multiSelect.contains(mod.projectId),
            )
            .padding(.vertical, ModrinthConstants.UIConstants.verticalPadding)
            .listRowInsets(EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8))
            .listRowSeparator(.hidden)
            .contentShape(.rect)
            .onTapGesture {
                onRowTap(mod)
            }
            .resourceRowSelection(
                projectId: mod.projectId,
                allowsDrag: allowsMultiSelect,
                onDrag: onDragSelection,
            )
            .onAppear {
                viewModel.loadNextPageIfNeeded(currentProjectId: mod.projectId)
            }
        }
    }
}
