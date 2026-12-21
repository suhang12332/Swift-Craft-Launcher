//
//  GameFormProtocols.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

// Configuration types for game form state management.
import Observation
import SwiftUI

/// Shared state between a game form's shell and its content view.
///
/// The shell (`GameFormView`) renders its footer from `isDownloading`,
/// `isFormValid`, and `isLoadingLoaderVersions`. The content view model mirrors
/// its own state into these properties with `updateParentState()`.
///
/// Confirm and cancel requests flow the other way as monotonic counters. The
/// content observes the counters with `onChange`, which avoids the
/// "set a Bool, handle it, then reset it" handshake.
@MainActor
@Observable
final class GameFormState {
    /// Whether the content is currently downloading or installing.
    var isDownloading = false
    /// Whether the content currently allows the user to confirm.
    var isFormValid = false
    /// Whether the content is loading loader versions.
    var isLoadingLoaderVersions = false
    /// Whether the form sheet is hidden while its installation continues.
    var isMinimized = false

    /// Retains the content view model while the form sheet is hidden.
    @ObservationIgnored var contentViewModel: AnyObject?

    /// Incremented whenever the user requests confirmation.
    private(set) var confirmRequestID = 0
    /// Incremented whenever the user requests cancellation.
    private(set) var cancelRequestID = 0

    /// Requests the content to start its installation flow.
    func requestConfirm() {
        confirmRequestID &+= 1
    }

    /// Requests the content to cancel its running flow.
    func requestCancel() {
        cancelRequestID &+= 1
    }
}

/// Everything a game form content view needs from the shared form shell.
struct GameFormConfiguration {
    /// State observed by both the shell and the content.
    let state: GameFormState

    /// Closes the form. Called when installation finishes or is cancelled.
    let close: @MainActor () -> Void
}

extension GameFormConfiguration {
    /// A configuration for view models that render their own footer and do not
    /// share state with `GameFormView`.
    @MainActor static var standalone: GameFormConfiguration {
        GameFormConfiguration(state: GameFormState()) { }
    }
}

/// A view model whose lifecycle is managed by the shared game form wiring.
///
/// `gameFormLifecycle` calls `setup` when the view appears and
/// `cleanupOnDisappear` when it leaves the hierarchy, so each form can own its
/// loading and cleanup rules without duplicating the lifecycle wiring.
@MainActor
protocol GameFormContentViewModel: AnyObject {
    /// Binds the repository and starts any initial loading.
    func setup(gameRepository: GameRepository)
    /// Cancels in-flight work and releases temporary artifacts.
    func cleanupOnDisappear()
}
