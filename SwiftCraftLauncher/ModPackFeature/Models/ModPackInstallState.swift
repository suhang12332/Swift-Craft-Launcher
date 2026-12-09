//
//  ModPackInstallState.swift
//  ModPackFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// Ordered progress phases of a modpack installation.
enum ModPackInstallPhase: Int, CaseIterable, Sendable {
    case overrides
    case files
    case dependencies

    var titleKey: String {
        switch self {
        case .overrides: "modpack.copying_files"
        case .files: "modpack.files.title"
        case .dependencies: "modpack.dependencies.title"
        }
    }
}

/// Progress of one modpack installation phase.
struct ModPackPhaseProgress: Sendable {
    var progress: Double = 0
    var currentFile: String = ""
    var completed: Int = 0
    var total: Int = 0
}

/// Tracks progress state during mod pack installation.
///
/// All phases are created before install work starts, so the progress view can
/// render every row at 0% up front instead of inserting a row when that phase
/// begins. This also gives the view stable content while the installation runs.
@MainActor
@Observable
final class ModPackInstallState {
    private(set) var isInstalling = false
    private(set) var phases = ModPackInstallPhase.allCases.map { _ in ModPackPhaseProgress() }

    @ObservationIgnored private var isProgressViewVisible = false
    @ObservationIgnored private var progressVisibilityContinuation: CheckedContinuation<Void, Never>?

    /// Creates the complete progress snapshot before any install work starts.
    func startInstallation(overridesTotal: Int, filesTotal: Int, dependenciesTotal: Int) {
        resumeProgressVisibilityWaiter()
        isProgressViewVisible = false
        phases = [
            ModPackPhaseProgress(total: overridesTotal),
            ModPackPhaseProgress(total: filesTotal),
            ModPackPhaseProgress(total: dependenciesTotal),
        ]
        isInstalling = true
    }

    func phase(_ phase: ModPackInstallPhase) -> ModPackPhaseProgress {
        phases[phase.rawValue]
    }

    func update(_ phase: ModPackInstallPhase, fileName: String, completed: Int, total: Int) {
        var value = phases[phase.rawValue]
        if completed >= value.completed {
            value.currentFile = fileName
        }
        value.completed = max(value.completed, completed)
        value.total = total
        value.progress = ProgressUtil.calculateProgress(completed: value.completed, total: total)
        phases[phase.rawValue] = value
    }

    /// Advances progress when a failed resource is handled (downloaded or skipped)
    /// so the resource download progress bars follow the retry results.
    func markHandledResource(name: String) {
        var value = phases[ModPackInstallPhase.files.rawValue]
        value.completed = min(value.completed + 1, value.total)
        value.currentFile = name
        value.progress = ProgressUtil.calculateProgress(completed: value.completed, total: value.total)
        phases[ModPackInstallPhase.files.rawValue] = value
    }

    /// Called by the progress view once it has been presented.
    func markProgressViewVisible() {
        guard !isProgressViewVisible else { return }
        isProgressViewVisible = true
        resumeProgressVisibilityWaiter()
    }

    /// Suspends the install pipeline until the progress panel is on screen.
    ///
    /// This replaces the old timing-based wait: the copy starts only after the
    /// view reports that it is visible. The timeout is a safety net for
    /// headless or failed presentations, not a rendering delay.
    func waitUntilProgressViewVisible(timeout: Duration = .seconds(3)) async {
        guard !isProgressViewVisible else { return }

        let timeoutTask = Task { [weak self] in
            try? await Task.sleep(for: timeout)
            guard !Task.isCancelled else { return }
            self?.markProgressViewVisible()
        }

        await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                if isProgressViewVisible {
                    continuation.resume()
                } else {
                    progressVisibilityContinuation = continuation
                }
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                self?.resumeProgressVisibilityWaiter()
            }
        }
        timeoutTask.cancel()
    }

    private func resumeProgressVisibilityWaiter() {
        progressVisibilityContinuation?.resume()
        progressVisibilityContinuation = nil
    }

    /// Resets all progress state to initial values.
    func reset() {
        isInstalling = false
        phases = ModPackInstallPhase.allCases.map { _ in ModPackPhaseProgress() }
        isProgressViewVisible = false
        resumeProgressVisibilityWaiter()
    }
}
