//
//  MinecraftAuthView.swift
//  PlayerFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// Displays the Microsoft authentication flow with status feedback.
struct MinecraftAuthView: View {
    @Environment(DIContainer.self)
    private var container

    var body: some View {
        VStack(spacing: 20) {
            switch container.system.minecraftAuthService.authState {
            case .idle:
                notAuthenticatedView
            case .waitingForBrowser:
                waitingForBrowserAuthView
            case .processing:
                processingAuthCodeView
            case let .authenticated(profile):
                authenticatedView(profile: profile)
            case let .error(message):
                errorView(message: message)
            }
        }
        .padding()
    }

    private var notAuthenticatedView: some View {
        AuthStatusView(
            systemImage: "person.crop.circle.badge.plus",
            titleKey: "minecraft.auth.title",
            subtitleKey: "minecraft.auth.subtitle",
            subtitleFont: .caption,
        )
    }

    private var waitingForBrowserAuthView: some View {
        AuthStatusView(
            systemImage: "person.crop.circle.badge.clock",
            titleKey: "minecraft.auth.waiting_browser",
            subtitleKey: "minecraft.auth.waiting_browser.subtitle",
        )
    }

    private var processingAuthCodeView: some View {
        AuthProcessingView()
    }

    private func authenticatedView(
        profile: MinecraftProfileResponse,
    ) -> some View {
        AuthenticatedProfileView(
            skinURL: profile.skins.first?.url,
            uuid: profile.id,
        ) {
            Text(profile.name)
                .font(.headline)
        }
    }

    private func errorView(message: String) -> some View {
        let hint = container.system.minecraftAuthService.authenticationIssue?
            .errorInfo
            .localized() ?? "minecraft.auth.retry_message".localized()

        return AuthErrorView(
            systemImage: "person.crop.circle.badge.exclamationmark",
            message: message,
            hint: hint,
        )
    }
}
