//
//  ResourceActionMenu.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

// A single menu button that groups the actions available for a local resource.
import SwiftUI

struct ResourceActionMenu: View {
    /// Whether an update is available for the resource.
    let isUpdateAvailable: Bool
    /// Whether the update operation is in progress.
    let isUpdateLoading: Bool
    /// Whether the resource is currently disabled.
    let isDisabled: Bool
    /// Whether an operation that blocks other actions is in progress.
    let isBusy: Bool
    /// Whether the resource is a server address that can be edited.
    let canEditServer: Bool

    let onEdit: () -> Void
    let onUpdate: () -> Void
    let onToggleDisabled: () -> Void
    let onDelete: () -> Void

    var body: some View {
        Menu {
            if canEditServer {
                Button(action: onEdit) {
                    Label("saveinfo.server.edit".localized(), systemImage: "square.and.pencil")
                }
            }

            if isUpdateAvailable {
                Button(action: onUpdate) {
                    Label("resource.update".localized(), systemImage: "arrow.triangle.2.circlepath")
                }
                .disabled(isBusy || isUpdateLoading)
            }

            if !canEditServer {
                Button(action: onToggleDisabled) {
                    if isDisabled {
                        Label("resource.enable".localized(), systemImage: "checkmark.circle")
                    } else {
                        Label("resource.disable".localized(), systemImage: "minus.circle")
                    }
                }
            }

            Divider()

            Button(role: .destructive, action: onDelete) {
                Label("common.delete".localized(), systemImage: "trash")
            }
            .disabled(isBusy)
        } label: {
            if isBusy || isUpdateLoading {
                ProgressView()
                    .controlSize(.mini)
                    .scaleEffect(1.3)
            } else {
                Text("common.action".localized())
            }
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.small)
        .fixedSize()
        .help("common.action".localized())
        .accessibilityLabel("common.action".localized())
    }
}
