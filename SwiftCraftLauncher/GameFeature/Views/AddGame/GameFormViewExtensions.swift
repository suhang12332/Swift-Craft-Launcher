//
//  GameFormViewExtensions.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

// View extensions for game form state listening and common error handling.
import SwiftUI

extension View {
    /// Applies the shared game form lifecycle: repository setup, state
    /// synchronization, footer requests, and cleanup when the content disappears.
    func gameFormLifecycle(
        viewModel: some BaseGameFormViewModel & GameFormContentViewModel,
        state: GameFormState,
        onAppear: (() -> Void)? = nil,
    ) -> some View {
        modifier(
            GameFormLifecycleModifier(
                viewModel: viewModel,
                state: state,
                onAppear: onAppear,
            ),
        )
    }
}

/// The shared lifecycle wiring for game form content views.
private struct GameFormLifecycleModifier<
    Model: BaseGameFormViewModel & GameFormContentViewModel,
>: ViewModifier {
    @Environment(GameRepository.self)
    private var gameRepository

    let viewModel: Model
    let state: GameFormState
    let onAppear: (() -> Void)?

    func body(content: Content) -> some View {
        content
            .onChange(of: viewModel.gameNameValidator.gameName) { oldValue, newValue in
                if oldValue != newValue {
                    viewModel.updateParentState()
                }
            }
            .onChange(of: viewModel.gameNameValidator.isGameNameDuplicate) { oldValue, newValue in
                if oldValue != newValue {
                    viewModel.updateParentState()
                }
            }
            .onChange(of: viewModel.gameInstaller.progress.isDownloading) { oldValue, newValue in
                if oldValue != newValue {
                    viewModel.updateParentState()
                }
            }
            .onChange(of: state.confirmRequestID) { _, _ in
                viewModel.handleConfirm()
            }
            .onChange(of: state.cancelRequestID) { _, _ in
                viewModel.handleCancel()
            }
            .onAppear {
                viewModel.setup(gameRepository: gameRepository)
                onAppear?()
            }
            .onDisappear {
                guard !state.isMinimized else { return }
                viewModel.cleanupOnDisappear()
                if state.contentViewModel === viewModel {
                    state.contentViewModel = nil
                }
            }
    }
}

extension BaseGameFormViewModel {
    func handleFileAccessError(_: Error, context _: String) {
        handleFileError(
            i18nKey: "error.filesystem.file_access_failed",
            message: "error.file.access.failed".localized(),
        )
    }

    func handleFileReadError(_: Error, context _: String) {
        handleFileError(
            i18nKey: "error.filesystem.file_read_failed",
            message: "error.file.read.failed".localized(),
        )
    }

    private func handleFileError(i18nKey: String, message: String) {
        let globalError = GlobalError.fileSystem(i18nKey: i18nKey, level: .notification)
        handleNonCriticalError(globalError, message: message)
    }
}

@MainActor
extension GameNameValidator {
    /// A binding to the validator's current game name.
    var gameNameBinding: Binding<String> {
        Binding(
            get: { self.gameName },
            set: { self.gameName = $0 },
        )
    }

    /// A binding to the validator's duplicate-name flag.
    var isGameNameDuplicateBinding: Binding<Bool> {
        Binding(
            get: { self.isGameNameDuplicate },
            set: { self.isGameNameDuplicate = $0 },
        )
    }
}
