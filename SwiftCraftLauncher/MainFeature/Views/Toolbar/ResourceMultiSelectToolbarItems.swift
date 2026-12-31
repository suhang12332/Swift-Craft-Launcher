//
//  ResourceMultiSelectToolbarItems.swift
//  MainFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// Toolbar menu for installing the selected resources at once.
struct ResourceMultiSelectToolbarItems: View {
    @Environment(ResourceDetailState.self)
    private var detailState

    private var multiSelect: ResourceMultiSelectState {
        detailState.multiSelect
    }

    var body: some View {
        Menu {
            Button {
                guard !detailState.isPreparingBatchInstall else { return }
                detailState.isPreparingBatchInstall = true
                detailState.batchInstallDetails = [:]
                let projects = multiSelect.projects
                Task {
                    detailState.batchInstallDetails = await BatchResourceInstallViewModel.loadDetails(for: projects)
                    detailState.isPreparingBatchInstall = false
                    detailState.showBatchInstallSheet = true
                }
            } label: {
                Label("global_resource.download".localized(), systemImage: "arrow.down.circle")
            }
            .disabled(detailState.isPreparingBatchInstall)

            Divider()

            Button {
                multiSelect.reset()
            } label: {
                Label("resource.multi_select.deselect".localized(), systemImage: "xmark.circle")
            }
        } label: {
            if detailState.isPreparingBatchInstall {
                ProgressView().controlSize(.small)
            } else {
                Label("common.action".localized(), systemImage: "ellipsis.circle")
            }
        }
        .help("common.action".localized())
        .disabled(multiSelect.isEmpty || detailState.isPreparingBatchInstall)
    }
}
