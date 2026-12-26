//
//  GameSettingsJavaRuntimeViewModel.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// View model for the Java runtime settings view, managing installed runtime detection.
@MainActor
@Observable
final class GameSettingsJavaRuntimeViewModel {
    /// The installed runtime component names, or `nil` while scanning is in progress.
    private(set) var installedRuntimeComponents: [String]?
    var selectedRuntimeComponent: String = ""

    func refreshInstalledRuntimes(showScanningIndicator: Bool) {
        if showScanningIndicator {
            installedRuntimeComponents = nil
            selectedRuntimeComponent = ""
        }
        Task { [weak self] in
            guard let self else { return }
            let list = await DIContainer.shared.system.javaManager.listInstalledRuntimeComponents()
            installedRuntimeComponents = list
            if list.isEmpty {
                selectedRuntimeComponent = ""
            } else if !list.contains(selectedRuntimeComponent) {
                selectedRuntimeComponent = list[0]
            }
        }
    }
}
