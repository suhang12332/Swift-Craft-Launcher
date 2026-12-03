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

        let xms = game.xms == 0 ? DIContainer.shared.ui.gameSettingsManager.globalXms : game.xms
        let xmx = game.xmx == 0 ? DIContainer.shared.ui.gameSettingsManager.globalXmx : game.xmx
        memoryRange = Double(xms) ... Double(xmx)
        environmentVariables = game.environmentVariables
            .replacingOccurrences(of: "\n", with: "\\n")
        javaPath = game.javaPath

        customJvmArguments = game.customJvmArguments ?? ""

        selectedGarbageCollector = GarbageCollector.resolved(
            rawValue: game.garbageCollector,
            javaVersion: currentJavaVersion,
        )
        optimizationPreset = OptimizationPreset.resolved(
            rawValue: game.optimizationPreset,
            garbageCollector: selectedGarbageCollector,
        )
    }

    /// Loads the `java --version` output for the currently effective Java path.
    func loadJavaVersionInfo() {
        let path = effectiveJavaPath

        guard !path.isEmpty else {
            javaVersionInfo = ""
            return
        }

        Task {
            let info = await DIContainer.shared.system.javaManager.getJavaVersionInfo(at: path) ?? ""
            await MainActor.run {
                if self.effectiveJavaPath == path {
                    self.javaVersionInfo = info
                }
            }
        }
    }
}
