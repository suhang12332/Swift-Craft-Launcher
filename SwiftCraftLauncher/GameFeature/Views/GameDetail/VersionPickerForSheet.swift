//
//  VersionPickerForSheet.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

// A version picker for selecting resource versions within a sheet.
import SwiftUI

struct VersionPickerForSheet: View {
    let project: ModrinthProject
    let resourceType: String
    let selectedGame: GameVersionInfo?
    @Binding var selectedVersion: ModrinthProjectDetailVersion?
    @Binding var availableVersions: [ModrinthProjectDetailVersion]
    @Binding var isLoading: Bool
    @Binding var mainVersionId: String
    /// Fractional download progress (0...1) shown beside the title; `nil` hides the percentage.
    var downloadProgress: Double?
    var onVersionChange: ((ModrinthProjectDetailVersion?) -> Void)?
    @State private var error: GlobalError?
    @State private var loadedQuery: VersionQuery?

    private struct VersionQuery: Equatable {
        let projectId: String
        let resourceType: String
        let gameVersion: String?
        let modLoader: String?
    }

    var body: some View {
        let query = VersionQuery(
            projectId: project.projectId,
            resourceType: resourceType,
            gameVersion: selectedGame?.gameVersion,
            modLoader: selectedGame?.modLoader,
        )

        VStack {
            if loadedQuery == query, !isLoading, !availableVersions.isEmpty {
                spacerView()
                Text(project.title)
                    .font(.headline)
                    .lineLimit(1)
                    .trailingDownloadPercent(downloadProgress)
                CommonMenuPicker(
                    selection: Binding(get: { selectedVersion }, set: { selectVersion($0) }),
                ) {
                    Text("global_resource.select_version".localized())
                } content: {
                    ForEach(availableVersions, id: \.id) { version in
                        if resourceType == ResourceType.shader.rawValue {
                            let loaders = version.loaders.joined(
                                separator: ", ",
                            )
                            Text(version.name + loaders).tag(
                                Optional(version),
                            )
                        } else {
                            Text(version.name).tag(Optional(version))
                        }
                    }
                }
            }
        }
        .task(id: query) { await loadVersions(for: query) }
        .onChange(of: selectedGame?.id) { _, _ in
            // Versions can be reused, but dependency checks are specific to the instance.
            if loadedQuery == query {
                onVersionChange?(selectedVersion)
            }
        }
    }

    private func loadVersions(for query: VersionQuery) async {
        guard !Task.isCancelled else { return }
        isLoading = true
        error = nil
        loadedQuery = nil
        availableVersions = []
        selectVersion(nil)
        defer {
            if !Task.isCancelled {
                isLoading = false
            }
        }

        do {
            guard !query.projectId.isEmpty else {
                throw GlobalError.validation(
                    i18nKey: "error.validation.project_id_empty",
                    level: .notification,
                    message: "project.projectId is empty when loading versions for project=\(project.title)",
                )
            }
            guard let gameVersion = query.gameVersion, let modLoader = query.modLoader else { return }

            let filtered = try await ModrinthService.fetchProjectVersionsFilter(
                id: query.projectId,
                selectedVersions: [gameVersion],
                selectedLoaders: [modLoader],
                type: query.resourceType,
            )
            try Task.checkCancellation()
            availableVersions = filtered
            loadedQuery = query
            selectVersion(filtered.first)
        } catch {
            guard !Task.isCancelled, !(error is CancellationError) else { return }
            self.error = GlobalError.from(error)
        }
    }

    private func selectVersion(_ version: ModrinthProjectDetailVersion?) {
        selectedVersion = version
        mainVersionId = version?.id ?? ""
        onVersionChange?(version)
    }
}
