//
//  AuthenticatedProfileView.swift
//  PlayerFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// A shared view showing the authenticated profile, its avatar, UUID and login hint.
///
/// The name area is supplied by the caller so each auth flow can render a plain
/// name or a profile picker.
struct AuthenticatedProfileView<NameContent: View>: View {
    let skinURL: String?
    let uuid: String
    let nameContent: NameContent

    init(
        skinURL: String?,
        uuid: String,
        @ViewBuilder nameContent: () -> NameContent,
    ) {
        self.skinURL = skinURL
        self.uuid = uuid
        self.nameContent = nameContent()
    }

    var body: some View {
        VStack(spacing: 20) {
            avatar

            VStack(spacing: 8) {
                Text("minecraft.auth.success".localized())
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.green)

                nameContent

                Text(String(format: "minecraft.auth.uuid".localized(), uuid))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .textSelection(.enabled)
            }

            Text("minecraft.auth.confirm_login".localized())
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    @ViewBuilder private var avatar: some View {
        if let skinURL, !skinURL.isEmpty {
            MinecraftSkinUtils(type: .url, src: skinURL.httpToHttps(), size: 64)
        } else {
            SkinAvatarPlaceholder(size: 64)
        }
    }
}
