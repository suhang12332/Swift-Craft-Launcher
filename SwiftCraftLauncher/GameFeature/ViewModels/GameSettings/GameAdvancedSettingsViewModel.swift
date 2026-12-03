//
//  GameAdvancedSettingsViewModel.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// View model for the game advanced settings view, managing memory, garbage collector, optimization, custom JVM arguments, and Java path configuration.
@MainActor
@Observable
final class GameAdvancedSettingsViewModel {
    var gameRepository: GameRepository?

    var memoryRange: ClosedRange<Double>
    var selectedGarbageCollector: GarbageCollector
    var optimizationPreset: OptimizationPreset
    var customJvmArguments: String
    var environmentVariables: String
    var javaPath: String
    var javaVersionInfo: String

    var saveTask: Task<Void, Never>?

    init() {
        memoryRange = Double(DIContainer.shared.ui.gameSettingsManager.globalXms) ... Double(DIContainer.shared.ui.gameSettingsManager.globalXmx)
        selectedGarbageCollector = .g1gc
        optimizationPreset = .balanced
        customJvmArguments = ""
        environmentVariables = ""
        javaPath = ""
        javaVersionInfo = ""
    }

    var currentGame: GameVersionInfo? {
        guard let gameId = DIContainer.shared.core.selectedGameManager.selectedGameId else { return nil }
        return gameRepository?.getGame(by: gameId)
    }

    /// The effective Java executable path, preferring the local override over the stored game configuration.
    var effectiveJavaPath: String {
        if !javaPath.isEmpty {
            return javaPath
        }
        return currentGame?.javaPath ?? ""
    }

    /// A description of the Java runtime details for display in an info popover.
    var javaDetailsDescription: String {
        JavaDetailsFormatting.description(
            javaExecutablePath: effectiveJavaPath,
            versionOutput: javaVersionInfo,
        )
    }

    /// The Java version of the currently selected game.
    var currentJavaVersion: Int {
        currentGame?.javaVersion ?? 8
    }

    /// The garbage collectors available for the current Java version.
    var availableGarbageCollectors: [GarbageCollector] {
        GarbageCollector.allCases.filter { $0.isSupported(by: currentJavaVersion) }
    }

    /// The optimization presets available for the currently selected garbage collector.
    var availableOptimizationPresets: [OptimizationPreset] {
        if selectedGarbageCollector == .g1gc {
            return OptimizationPreset.allCases
        }
        return OptimizationPreset.allCases.filter { $0 != .maximum }
    }

    func setRepository(_ repository: GameRepository) {
        gameRepository = repository
    }

    func onAppearOrGameChanged() {
        loadCurrentSettings()
        loadJavaVersionInfo()
    }

    func didSelectGarbageCollector() {
        selectedGarbageCollector = GarbageCollector.resolved(
            rawValue: selectedGarbageCollector.rawValue,
            javaVersion: currentJavaVersion,
        )
        optimizationPreset = optimizationPreset.normalized(for: selectedGarbageCollector)
        autoSave()
    }

    func didSelectOptimizationPreset() {
        optimizationPreset = optimizationPreset.normalized(for: selectedGarbageCollector)
        autoSave()
    }

    func didChangeMemoryRange() {
        autoSave()
    }

    func didChangeCustomJvmArguments() {
        autoSave()
    }

    func didChangeEnvironmentVariables() {
        autoSave()
    }

    func resetJavaPathSafely() {
        guard let game = currentGame else { return }

        Task {
            let defaultPath = await DIContainer.shared.system.javaManager.findDefaultJavaPath(for: game.gameVersion)
            await MainActor.run {
                guard self.currentGame?.id == game.id else { return }
                self.javaPath = defaultPath
                self.autoSave()
                self.loadJavaVersionInfo()
            }
        }
    }

    /// Resets the per-game memory allocation to the current global values.
    func resetMemoryAllocation() {
        memoryRange = Double(DIContainer.shared.ui.gameSettingsManager.globalXms)
            ... Double(DIContainer.shared.ui.gameSettingsManager.globalXmx)
        autoSave()
    }

    func handleJavaPathSelection(_ result: Result<[URL], Error>) async {
        switch result {
        case let .success(urls):
            guard let url = urls.first else { return }

            let fileManager = FileManager.default
            guard fileManager.fileExists(atPath: url.path) else {
                DIContainer.shared.core.errorHandler.handle(GlobalError.fileSystem(
                    i18nKey: "error.filesystem.file_not_found",
                    level: .notification,
                    source: .settings,
                ))
                return
            }

            if await DIContainer.shared.system.javaManager.canJavaRun(at: url.javaPath) {
                javaPath = url.javaPath
                autoSave()
                loadJavaVersionInfo()
                AppLog.game.info("Java path set to: \(url.javaPath)")
            } else {
                DIContainer.shared.core.errorHandler.handle(GlobalError.validation(
                    i18nKey: "error.validation.invalid_java_executable",
                    level: .popup,
                    source: .settings,
                ))
            }

        case .failure:
            DIContainer.shared.core.errorHandler.handle(GlobalError.fileSystem(
                i18nKey: "error.filesystem.java_path_selection_failed",
                level: .notification,
                source: .settings,
            ))
        }
    }
}
