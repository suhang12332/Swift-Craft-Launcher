//
//  GameFormViewExtensions.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

// View extensions for game form state listening and common error handling.
import SwiftUI

extension View {
    /// A modifier that observes game form state changes and triggers parent updates.
    func gameFormStateListeners(
        viewModel: some BaseGameFormViewModel,
        triggerConfirm: Binding<Bool>,
        triggerCancel: Binding<Bool>,
    ) -> some View {
        onChange(of: viewModel.gameNameValidator.gameName) { oldValue, newValue in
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
        .onChange(of: triggerConfirm.wrappedValue) { _, newValue in
            if newValue {
                viewModel.handleConfirm()
                triggerConfirm.wrappedValue = false
            }
        }
        .onChange(of: triggerCancel.wrappedValue) { _, newValue in
            if newValue {
                viewModel.handleCancel()
                triggerCancel.wrappedValue = false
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
