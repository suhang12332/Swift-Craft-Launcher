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

    let onMenuOpen: () -> Void
    let onEdit: () -> Void
    let onUpdate: () -> Void
    let onToggleDisabled: () -> Void
    let onDelete: () -> Void

    var body: some View {
        DynamicMenu(onMenuOpen: onMenuOpen) {
            if canEditServer {
                Button(action: onEdit) {
                    Text("saveinfo.server.edit".localized())
                }
            }

            if isUpdateAvailable {
                Button(action: onUpdate) {
                    Text("resource.update".localized())
                }
                .disabled(isUpdateLoading)
            }

            if !canEditServer {
                Button(action: onToggleDisabled) {
                    if isDisabled {
                        Text("resource.enable".localized())
                    } else {
                        Text("resource.disable".localized())
                    }
                }
            }

            Divider()

            Button(role: .destructive, action: onDelete) {
                Text("common.delete".localized())
            }
            .disabled(isBusy)
        } label: {
            Text("common.action".localized())
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.small)
        .fixedSize()
        .help("common.action".localized())
        .accessibilityLabel("common.action".localized())
    }
}
