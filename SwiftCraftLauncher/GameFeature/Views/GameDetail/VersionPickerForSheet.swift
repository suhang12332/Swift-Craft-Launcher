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
    /// Fractional download progress (0...1) shown beside the title; `nil` hides the percentage.
    var downloadProgress: Double?
    var onVersionChange: ((ModrinthProjectDetailVersion?) -> Void)?

    var body: some View {
        VStack {
            if !isLoading, !availableVersions.isEmpty {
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
    }

    private func selectVersion(_ version: ModrinthProjectDetailVersion?) {
        onVersionChange?(version)
    }
}
