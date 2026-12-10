//
//  AuthStatusView.swift
//  PlayerFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// A shared status placeholder used by the authentication flows.
struct AuthStatusView: View {
    let systemImage: String
    let titleKey: String
    let subtitleKey: String
    var subtitleFont: Font = .subheadline

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: systemImage)
                .font(.system(size: 46))
                .symbolRenderingMode(.multicolor)
                .symbolVariant(.none)
                .foregroundColor(.secondary)
            Text(titleKey.localized())
                .font(.headline)
                .multilineTextAlignment(.center)
            Text(subtitleKey.localized())
                .font(subtitleFont)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
    }
}

/// A shared failure placeholder used by the authentication flows.
struct AuthErrorView: View {
    let systemImage: String
    let message: String
    var hint: String?

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: systemImage)
                .font(.system(size: 46))
                .symbolRenderingMode(.multicolor)
                .symbolVariant(.none)
                .foregroundColor(.secondary)

            Text("minecraft.auth.failed".localized())
                .font(.headline)
                .foregroundColor(.red)

            Text(message)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            if let hint {
                Text(hint)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
    }
}

/// A shared loading placeholder used by the authentication flows.
struct AuthProcessingView: View {
    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.small)

            Text("minecraft.auth.processing.title".localized())
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            Text("minecraft.auth.processing.subtitle".localized())
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
    }
}
