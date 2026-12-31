//
//  ResourceRowSelection.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// Collects resource row frames so drag selection can resolve the rows crossed by the pointer.
struct ResourceRowFramePreferenceKey: PreferenceKey {
    static let defaultValue: [String: CGRect] = [:]

    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue()) { _, latest in
            latest
        }
    }
}

/// Stores resource row frames without triggering SwiftUI updates while dragging.
@MainActor
final class ResourceRowFrameStore {
    var frames: [String: CGRect] = [:]
}

/// Records a row's frame and reports Command-drags used for adding a range of rows.
struct ResourceRowSelectionModifier: ViewModifier {
    let projectId: String
    let allowsDrag: Bool
    let onDrag: (_ anchorId: String, _ location: CGPoint) -> Void

    func body(content: Content) -> some View {
        content
            .background {
                GeometryReader { proxy in
                    Color.clear.preference(
                        key: ResourceRowFramePreferenceKey.self,
                        value: [projectId: proxy.frame(in: .global)],
                    )
                }
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 4, coordinateSpace: .global)
                    .modifiers(.command)
                    .onChanged { value in
                        onDrag(projectId, value.location)
                    },
                including: allowsDrag ? .all : .none,
            )
    }
}

/// Resolves click and drag gestures into a selection of available projects.
@MainActor
enum ResourceDragSelection {
    /// Handles a Shift-click by selecting the range from the current anchor to the clicked project.
    static func handleShiftClick(
        projectId: String,
        projects: [ModrinthProject],
        unavailableIds: Set<String>,
        multiSelect: ResourceMultiSelectState,
    ) {
        guard let targetIndex = projects.firstIndex(where: { $0.projectId == projectId }),
              !unavailableIds.contains(projectId) else { return }
        guard let anchorId = multiSelect.anchorProjectId,
              !unavailableIds.contains(anchorId),
              let anchorIndex = projects.firstIndex(where: { $0.projectId == anchorId }) else {
            multiSelect.replace(with: [projects[targetIndex]], anchorId: projectId)
            return
        }
        let lower = min(anchorIndex, targetIndex)
        let upper = max(anchorIndex, targetIndex)
        let selected = availableProjects(
            in: lower ... upper,
            projects: projects,
            unavailableIds: unavailableIds,
        )
        multiSelect.replace(with: selected, anchorId: anchorId)
    }

    /// Adds the available projects between the anchor row and the row at the pointer location.
    static func appendRange(
        anchorId: String,
        location: CGPoint,
        projects: [ModrinthProject],
        frames: [String: CGRect],
        unavailableIds: Set<String>,
        multiSelect: ResourceMultiSelectState,
    ) {
        guard let anchorIndex = projects.firstIndex(where: { $0.projectId == anchorId }) else { return }
        let currentIndex = nearestIndex(to: location, projects: projects, frames: frames) ?? anchorIndex
        let lower = min(anchorIndex, currentIndex)
        let upper = max(anchorIndex, currentIndex)
        let selected = availableProjects(
            in: lower ... upper,
            projects: projects,
            unavailableIds: unavailableIds,
        )
        multiSelect.append(selected, anchorId: anchorId)
    }

    private static func availableProjects(
        in range: ClosedRange<Int>,
        projects: [ModrinthProject],
        unavailableIds: Set<String>,
    ) -> [ModrinthProject] {
        projects[range].filter { !unavailableIds.contains($0.projectId) }
    }

    private static func nearestIndex(
        to location: CGPoint,
        projects: [ModrinthProject],
        frames: [String: CGRect],
    ) -> Int? {
        var nearest: (index: Int, distance: CGFloat)?
        for (index, project) in projects.enumerated() {
            guard let frame = frames[project.projectId] else { continue }
            let distance: CGFloat
            if location.y < frame.minY {
                distance = frame.minY - location.y
            } else if location.y > frame.maxY {
                distance = location.y - frame.maxY
            } else {
                distance = 0
            }
            if nearest.map({ distance < $0.distance }) ?? true {
                nearest = (index, distance)
            }
        }
        return nearest?.index
    }
}

extension View {
    /// Makes a row participate in Command-drag range selection.
    func resourceRowSelection(
        projectId: String,
        allowsDrag: Bool,
        onDrag: @escaping (_ anchorId: String, _ location: CGPoint) -> Void,
    ) -> some View {
        modifier(
            ResourceRowSelectionModifier(
                projectId: projectId,
                allowsDrag: allowsDrag,
                onDrag: onDrag,
            ),
        )
    }
}
