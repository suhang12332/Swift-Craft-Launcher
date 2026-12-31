//
//  ResourceMultiSelectState.swift
//  ResourceFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import Observation

/// Selection state for installing several search results into the current game at once.
@MainActor
@Observable
final class ResourceMultiSelectState {
    /// Selected projects in the order they were picked.
    private(set) var projects: [ModrinthProject] = []

    /// The project where the last click or drag started, used by Shift-click range selection.
    private(set) var anchorProjectId: String?

    /// Whether no project is selected.
    var isEmpty: Bool { projects.isEmpty }

    /// Whether the project with the given identifier is selected.
    func contains(_ projectId: String) -> Bool {
        projects.contains { $0.projectId == projectId }
    }

    /// Adds or removes a project from the selection.
    func toggle(_ project: ModrinthProject) {
        if let index = projects.firstIndex(where: { $0.projectId == project.projectId }) {
            projects.remove(at: index)
        } else {
            projects.append(project)
        }
        anchorProjectId = project.projectId
    }

    /// Removes projects with the given identifiers from the selection.
    func remove(_ projectIds: Set<String>) {
        guard !projectIds.isEmpty else { return }
        projects.removeAll { projectIds.contains($0.projectId) }
        if let anchorProjectId, projectIds.contains(anchorProjectId) {
            self.anchorProjectId = nil
        }
    }

    /// Replaces the selection with the given projects.
    func replace(with newProjects: [ModrinthProject], anchorId: String) {
        anchorProjectId = anchorId
        guard newProjects.map(\.projectId) != projects.map(\.projectId) else { return }
        projects = newProjects
    }

    /// Adds the given projects to the selection, preserving existing selected projects.
    func append(_ newProjects: [ModrinthProject], anchorId: String) {
        anchorProjectId = anchorId
        let existingIds = Set(projects.map(\.projectId))
        let additions = newProjects.filter { !existingIds.contains($0.projectId) }
        guard !additions.isEmpty else { return }
        projects.append(contentsOf: additions)
    }

    /// Clears the selection.
    func reset() {
        projects.removeAll()
        anchorProjectId = nil
    }
}

extension ResourceType {
    /// Whether local resource lists support selecting multiple items of this type (batch delete).
    var supportsMultiSelect: Bool {
        switch self {
        case .mod, .shader, .resourcepack, .datapack:
            return true
        case .modpack, .minecraftJavaServer:
            return false
        }
    }

    /// Whether multiple items of this type can be installed together (batch install).
    var supportsBatchInstall: Bool {
        self == .mod
    }
}
