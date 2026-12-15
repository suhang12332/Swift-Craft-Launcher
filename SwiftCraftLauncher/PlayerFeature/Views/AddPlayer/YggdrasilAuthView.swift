//
//  YggdrasilAuthView.swift
//  PlayerFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// A view for authenticating with Yggdrasil-compatible Minecraft servers.
struct YggdrasilAuthView: View {
    @Environment(DIContainer.self)
    private var container
    @State private var viewModel = YggdrasilAuthViewModel()

    private let servers = YggdrasilServerPresets.servers

    init() {
        CommonYggdrasilProfileParsersConfigurator.bootstrap()
    }

    var body: some View {
        VStack {
            if container.system.yggdrasilAuthService.currentServer == nil {
                serverPickerSection
            } else {
                authStateSection
            }
        }
        .onChange(of: viewModel.selectedOption) { _, newValue in
            viewModel.onSelectedOptionChanged(newValue, authService: container.system.yggdrasilAuthService)
        }
        .onAppear {
            guard viewModel.selectedOption == nil else { return }
            let presetBaseURL = container.ui.playerSettingsManager.defaultYggdrasilServerBaseURL
            guard !presetBaseURL.isEmpty else { return }
            if let preset = servers.first(where: { $0.baseURL.absoluteString == presetBaseURL }) {
                viewModel.selectedOption = preset
            }
        }
        .onDisappear {
            viewModel.onDisappear(authService: container.system.yggdrasilAuthService)
        }
    }

    private var serverPickerSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text("yggdrasil.server.select".localized())
                    .font(.headline)

                Text("yggdrasil.server.select.description".localized())
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }

            Picker("yggdrasil.server.picker".localized(), selection: $viewModel.selectedOption) {
                Text("yggdrasil.server.please_select".localized())
                    .tag(nil as YggdrasilServerConfig?)

                ForEach(servers, id: \.self) { server in
                    Text(server.name).tag(server as YggdrasilServerConfig?)
                }
            }
            .pickerStyle(.menu)
        }
    }

    private var authStateSection: some View {
        VStack(spacing: 20) {
            switch container.system.yggdrasilAuthService.authState {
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
            systemImage: "person.crop.circle.badge.questionmark",
            titleKey: "yggdrasil.auth.ready",
            subtitleKey: "yggdrasil.auth.ready.subtitle",
            subtitleFont: .caption,
        )
    }

    private var waitingForBrowserAuthView: some View {
        AuthStatusView(
            systemImage: "person.crop.circle.badge.clock",
            titleKey: "yggdrasil.auth.waiting_browser",
            subtitleKey: "yggdrasil.auth.waiting_browser.subtitle",
        )
    }

    private var processingAuthCodeView: some View {
        AuthProcessingView()
    }

    private func authenticatedView(profile: YggdrasilProfile) -> some View {
        let profiles = container.system.yggdrasilAuthService.authenticatedProfiles.isEmpty ? [profile] : container.system.yggdrasilAuthService.authenticatedProfiles
        let selection = Binding<String>(
            get: { profile.id },
            set: { newId in
                viewModel.selectAuthenticatedProfile(id: newId, authService: container.system.yggdrasilAuthService)
            },
        )

        return AuthenticatedProfileView(
            skinURL: profile.skins.first?.url,
            uuid: profile.id,
        ) {
            profileNameSection(
                profiles: profiles,
                selection: selection,
                currentProfile: profile,
            )
        }
    }

    @ViewBuilder
    private func profileNameSection(
        profiles: [YggdrasilProfile],
        selection: Binding<String>,
        currentProfile: YggdrasilProfile,
    ) -> some View {
        if profiles.count > 1 {
            Picker("", selection: selection) {
                ForEach(profiles, id: \.id) { p in
                    Text(p.name).tag(p.id)
                }
            }
            .pickerStyle(.menu)
            .fixedSize()
            .labelsHidden()
        } else {
            Text(currentProfile.name)
                .font(.headline)
        }
    }

    private func errorView(message: String) -> some View {
        AuthErrorView(
            systemImage: "person.crop.circle.badge.exclamationmark",
            message: message,
        )
    }
}
