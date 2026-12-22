//
//  MainAlertPresenter.swift
//  MainFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import AppKit
import CrashReportKit
import Foundation
import SwiftUI

/// The content of an alert presented over the main window.
struct MainAlert {
    let title: String
    let message: String
    let buttons: [PresenterAlertButton]
}

/// Presents the main window's modal alerts from a single source of truth.
@MainActor
@Observable
final class MainAlertPresenter {
    private(set) var currentAlert: MainAlert?

    private var launchConfirmationContinuation: CheckedContinuation<Bool, Never>?

    /// Shows a resource action precondition prompt.
    func presentResourcePrecondition(_ type: ResourceButtonAlertType) {
        present(
            MainAlert(
                title: type.title,
                message: type.message,
                buttons: [
                    PresenterAlertButton(title: "common.confirm".localized()),
                ],
            ),
        )
    }

    /// Shows an abnormal game exit alert with crash log actions.
    func presentGameCrash(directory: URL) {
        present(
            MainAlert(
                title: "error.game_launch.game_crashed".localized(),
                message: "error.game_launch.game_crashed.description".localized(),
                buttons: [
                    PresenterAlertButton(title: "menu.open.log".localized()) {
                        NSWorkspace.shared.open(directory)
                    },
                    PresenterAlertButton(title: "menu.export.log".localized()) {
                        CrashReportSavePanel.present(gameDirectory: directory) { errorDescription in
                            AppLog.game.error(
                                "Failed to export crash report for \(directory.lastPathComponent): \(errorDescription)",
                            )
                        }
                    },
                    PresenterAlertButton(title: "common.close".localized(), role: .cancel),
                ],
            ),
        )
    }

    /// Asks whether to continue launching while the system is under memory pressure.
    func confirmLaunchUnderMemoryPressure(for level: MemoryPressureLevel) async -> Bool {
        await requestLaunchConfirmation(
            title: "game_launch.memory_pressure.title".localized(),
            message: level.localizedMessage,
        )
    }

    /// Asks whether to continue launching without the authlib-injector agent.
    func confirmLaunchWithoutAuthlibInjector() async -> Bool {
        await requestLaunchConfirmation(
            title: "game_launch.authlib_injector_missing.title".localized(),
            message: "game_launch.authlib_injector_missing.message".localized(),
        )
    }

    /// Dismisses the current alert, declining any pending launch confirmation.
    func dismiss() {
        finishAlert(continueLaunch: false)
    }

    private func requestLaunchConfirmation(title: String, message: String) async -> Bool {
        await withCheckedContinuation { continuation in
            present(
                MainAlert(
                    title: title,
                    message: message,
                    buttons: [
                        PresenterAlertButton(title: "common.continue".localized()) { [weak self] in
                            self?.finishAlert(continueLaunch: true)
                        },
                        PresenterAlertButton(title: "common.close".localized(), role: .cancel),
                    ],
                ),
            )
            launchConfirmationContinuation = continuation
        }
    }

    private func finishAlert(continueLaunch: Bool) {
        currentAlert = nil
        let continuation = launchConfirmationContinuation
        launchConfirmationContinuation = nil
        continuation?.resume(returning: continueLaunch)
    }

    private func present(_ alert: MainAlert) {
        dismiss()
        currentAlert = alert
    }
}

extension View {
    /// Presents the alert currently owned by the main alert presenter.
    @MainActor
    func mainAlert(_ presenter: MainAlertPresenter) -> some View {
        let alert = presenter.currentAlert
        return presenterAlert(
            isPresented: Binding(
                get: { presenter.currentAlert != nil },
                set: { isPresented in
                    if !isPresented {
                        presenter.dismiss()
                    }
                },
            ),
            title: alert?.title ?? "",
            message: alert?.message ?? "",
            buttons: alert?.buttons ?? [],
        )
    }
}
