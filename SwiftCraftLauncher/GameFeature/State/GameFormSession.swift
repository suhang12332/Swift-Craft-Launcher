//
//  GameFormSession.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Observation

/// Retains a game form's state and content view model across sheet dismissal,
/// allowing an in-flight installation window to be hidden and restored.
@MainActor
@Observable
final class GameFormSession {
    var mode: GameFormMode
    let state = GameFormState()
    @ObservationIgnored let onHide: @MainActor () -> Void
    @ObservationIgnored let onClose: @MainActor () -> Void

    init(
        initialMode: GameFormMode,
        onHide: @escaping @MainActor () -> Void,
        onClose: @escaping @MainActor () -> Void,
    ) {
        mode = initialMode
        self.onHide = onHide
        self.onClose = onClose
    }

    /// Cleans up the retained content view model when the sheet is not mounted.
    func cleanupRetainedContent() {
        (state.contentViewModel as? GameFormContentViewModel)?.cleanupOnDisappear()
        state.contentViewModel = nil
    }
}
