//
//  ModPackDependencyInstaller.swift
//  ModPackFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Installs all required dependencies defined by a modpack.
enum ModPackDependencyInstaller {
    static var downloadSemaphoreValue: Int {
        max(1, DIContainer.shared.ui.gameSettingsManager.concurrentDownloads / 4)
    }
}

// ModPackCounter removed — replaced by shared AtomicCounter actor.
