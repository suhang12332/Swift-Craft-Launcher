//
//  AppWindowGroups.swift
//  MainFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// Defines the auxiliary window groups for the application.
extension SwiftCraftLauncherApp {
    @SceneBuilder
    func auxiliaryWindowGroup() -> some Scene {
        WindowGroup(for: AuxiliaryWindowID.self) { $windowID in
            if let windowID {
                AuxiliaryWindowScene(
                    windowID: windowID,
                    onDismiss: { $windowID.wrappedValue = nil },
                    gameRepository: gameRepository,
                )
                .environment(container)
            }
        }
    }
}

private struct AuxiliaryWindowScene: View {
    @Environment(DIContainer.self)
    private var container

    let windowID: AuxiliaryWindowID
    let onDismiss: () -> Void
    let gameRepository: GameRepository

    var body: some View {
        Group {
            switch windowID {
            case .contributors:
                AboutView(showingAcknowledgements: false)
            case .acknowledgements:
                AboutView(showingAcknowledgements: true)
            case .javaDownload:
                JavaDownloadWindowContent()
            case .skinPreview:
                SkinPreviewWindowContent()
            case .failedResources:
                ModPackFailedResourcesWindowContent()
                    .environment(gameRepository)
            }
        }
        .navigationTitle(windowID.configuration.titleKey.localized())
        .preferredColorScheme(container.ui.themeManager.preferredColorScheme)
        .frame(
            minWidth: windowID.configuration.size.width,
            idealWidth: windowID.configuration.size.width,
            minHeight: windowID.configuration.sizesHeightToContent ? nil : windowID.configuration.size.height,
            idealHeight: windowID.configuration.sizesHeightToContent ? nil : windowID.configuration.size.height,
        )
        .background(
            WindowAccessor { window in
                WindowStyleHelper.configureAuxiliaryWindow(window)
            },
        )
        .onAppear {
            container.ui.windowManager.registerDismissAction(onDismiss, for: windowID)
        }
        .onDisappear {
            container.ui.windowManager.unregisterDismissAction(for: windowID)
            container.ui.windowManager.clearPayload(for: windowID)
        }
    }
}

private struct JavaDownloadWindowContent: View {
    @Environment(DIContainer.self)
    private var container

    var body: some View {
        JavaDownloadProgressWindow(downloadState: container.system.javaDownloadManager.downloadState)
    }
}

private struct SkinPreviewWindowContent: View {
    @Environment(DIContainer.self)
    private var container

    var body: some View {
        if let data = container.ui.windowManager.readPayload(for: .skinPreview, as: SkinPreviewData.self) {
            SkinPreviewWindowView(data: data)
        }
    }
}
