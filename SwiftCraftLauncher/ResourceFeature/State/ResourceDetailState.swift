//
//  ResourceDetailState.swift
//  ResourceFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Observation

/// Aggregates sidebar selection, game/resource type, and project detail state.
///
/// Intended to be provided via `@Environment` to reduce `@Binding` proliferation.
@MainActor
@Observable
public final class ResourceDetailState {
    public var selectedItem: SidebarItem
    public var gameType: Bool // false = local, true = server
    public var gameId: String?
    public var gameResourcesType: String
    public var selectedProjectId: String? {
        didSet {
            if selectedProjectId != oldValue {
                loadedProjectDetail = nil
            }
        }
    }

    public var loadedProjectDetail: ModrinthProjectDetail?
    public var showInstallSheet: Bool = false
    public var showBatchInstallSheet: Bool = false
    var batchInstallDetails: [String: ModrinthProjectDetail] = [:]
    var isPreparingBatchInstall = false
    public var currentProject: ModrinthProject?
    var compatibleGames = GlobalInstallOptions()
    var multiSelect = ResourceMultiSelectState()
    var pendingBatchDeleteProjects: [ModrinthProject]?

    /// Whether the currently displayed resource list supports selecting multiple items.
    /// Online lists only support batch installing mods; local lists support batch deleting
    /// mods, shaders, resource packs, and data packs.
    var supportsMultiSelect: Bool {
        guard case .game = selectedItem,
              selectedProjectId == nil,
              let resourceType = ResourceType(from: gameResourcesType) else { return false }
        return gameType ? resourceType.supportsBatchInstall : resourceType.supportsMultiSelect
    }

    public init(
        selectedItem: SidebarItem = .resource(.mod),
        gameType: Bool = true,
        gameId: String? = nil,
        gameResourcesType: String = ResourceType.mod.rawValue,
        selectedProjectId: String? = nil,
        loadedProjectDetail: ModrinthProjectDetail? = nil,
        loadedProjectDetailV3 _: ModrinthProjectDetailV3? = nil,
    ) {
        self.selectedItem = selectedItem
        self.gameType = gameType
        self.gameId = gameId
        self.gameResourcesType = gameResourcesType
        self.selectedProjectId = selectedProjectId
        self.loadedProjectDetail = loadedProjectDetail
    }

    /// Clears the current project and game selection.
    public func clearSelection() {
        selectedProjectId = nil
        loadedProjectDetail = nil
    }
}
