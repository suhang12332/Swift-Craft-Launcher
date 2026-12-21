//
//  AddGameFormPresenter.swift
//  MainFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Observation

/// Owns the add-game form session presented from the main toolbar.
@MainActor
@Observable
final class AddGameFormPresenter {
    private(set) var session: GameFormSession?
    var isPresented = false

    var hasMinimizedSession: Bool {
        session?.state.isMinimized == true
    }

    var showsDownloadIcon: Bool {
        guard let state = session?.state else { return false }
        return state.isMinimized && state.isDownloading
    }

    func present(initialMode: GameFormMode = .creation) {
        if session != nil {
            restore()
            return
        }
        let session = GameFormSession(
            initialMode: initialMode,
            onHide: { [weak self] in
                self?.minimize()
            },
            onClose: { [weak self] in
                self?.close()
            },
        )
        self.session = session
        isPresented = true
    }

    func minimize() {
        guard isPresented, let session else { return }
        session.state.isMinimized = true
        isPresented = false
    }

    func restore() {
        guard let session, session.state.isMinimized else { return }
        session.state.isMinimized = false
        isPresented = true
    }

    func close() {
        guard let session else { return }
        let wasMinimized = session.state.isMinimized
        isPresented = false
        if wasMinimized {
            session.state.isMinimized = false
            session.cleanupRetainedContent()
            self.session = nil
        }
    }

    func handleSheetDismissRequest() {
        guard let session, !session.state.isMinimized else { return }
        close()
    }

    func sheetDidDisappear() {
        guard !isPresented, session?.state.isMinimized != true else { return }
        session = nil
    }
}
