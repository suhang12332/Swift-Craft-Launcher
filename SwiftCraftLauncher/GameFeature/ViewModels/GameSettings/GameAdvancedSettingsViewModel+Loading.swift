//
//  GameAdvancedSettingsViewModel+Loading.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Extension providing settings loading and Java version info retrieval.
extension GameAdvancedSettingsViewModel {
    func loadCurrentSettings() {
        guard let game = currentGame else { return }
        isLoadingSettings = true
        defer { isLoadingSettings = false }

        let xms = game.xms == 0 ? DIContainer.shared.ui.gameSettingsManager.globalXms : game.xms
        let xmx = game.xmx == 0 ? DIContainer.shared.ui.gameSettingsManager.globalXmx : game.xmx
        memoryRange = Double(xms) ... Double(xmx)
        environmentVariables = game.environmentVariables
            .replacingOccurrences(of: "\n", with: "\\n")
        javaPath = game.javaPath

        customJvmArguments = game.customJvmArguments ?? ""

        if let savedGC = game.garbageCollector.flatMap(GarbageCollector.init(rawValue:)),
           savedGC.isSupported(by: currentJavaVersion) {
            selectedGarbageCollector = savedGC
        } else {
            selectedGarbageCollector = availableGarbageCollectors.first ?? .g1gc
        }

        let savedPreset = game.optimizationPreset.flatMap(OptimizationPreset.init(rawValue:)) ?? .balanced
        optimizationPreset = savedPreset == .maximum && selectedGarbageCollector != .g1gc
            ? .balanced
            : savedPreset
    }

    /// Loads the `java --version` output for the currently effective Java path.
    func loadJavaVersionInfo() {
        let path = effectiveJavaPath

        guard !path.isEmpty else {
            javaVersionInfo = ""
            return
        }

        Task {
            let info = DIContainer.shared.system.javaManager.getJavaVersionInfo(at: path) ?? ""
            await MainActor.run {
                if self.effectiveJavaPath == path {
                    self.javaVersionInfo = info
                }
            }
        }
    }
}
