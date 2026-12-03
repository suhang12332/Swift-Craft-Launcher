//
//  YggdrasilAuthService.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import SwiftUI

/// Manages OAuth2 authentication with Yggdrasil-compatible authentication servers.
@MainActor
@Observable
final class YggdrasilAuthService {
    /// The current authentication state.
    var authState: YggdrasilAuthState = .idle

    /// Whether an authentication request is in progress.
    var isLoading: Bool = false

    /// The currently selected Yggdrasil server configuration.
    var currentServer: YggdrasilServerConfig?

    /// The list of player profiles returned after authentication.
    var authenticatedProfiles: [YggdrasilProfile] = []

    private let authorizationFlow = OAuth2AuthorizationFlow()

    /// Sets the Yggdrasil server to use for authentication.
    func setServer(_ config: YggdrasilServerConfig) {
        currentServer = config
        authenticatedProfiles = []
        if case .authenticated = authState {
            authState = .idle
        }
    }

    /// Selects a player profile from the authenticated profiles list.
    func selectAuthenticatedProfile(id: String) {
        guard let profile = authenticatedProfiles.first(where: { $0.id == id }) else { return }
        authState = .authenticated(profile: profile)
    }

    /// Starts the Yggdrasil OAuth2 authorization code login flow.
    func startAuthentication() async {
        authorizationFlow.cancel()
        authenticatedProfiles = []

        guard let server = currentServer else {
            authState = .error("yggdrasil.error.server_not_selected".localized())
            return
        }

        let pkce = server.usesPKCE ? OAuth2PKCE.generate() : nil

        guard let authURL = server.authorizationURL(pkce: pkce) else {
            authState = .error("yggdrasil.error.build_authorize_url_failed".localized())
            return
        }

        isLoading = true
        authState = .waitingForBrowser

        do {
            switch try await authorizationFlow.requestAuthorizationCode(
                authorizationURL: authURL,
                callbackScheme: server.redirectURI.scheme,
                prefersEphemeral: DIContainer.shared.ui.playerSettingsManager.enableEphemeralWebLogin,
            ) {
            case let .authorized(code):
                await handleAuthorizationCode(code, server: server, pkce: pkce)

            case .cancelled, .denied:
                AppLog.common.info("User cancelled or denied Yggdrasil authorization")
                authState = .idle
                isLoading = false
            }
        } catch let error as OAuth2AuthorizationError {
            handleAuthorizationError(error)
        } catch {
            handleAuthorizationError(.sessionFailed(error.localizedDescription))
        }
    }

    /// Clears the authentication state and cancels any active sessions.
    func logout() {
        authState = .idle
        isLoading = false
        authorizationFlow.cancel()
        currentServer = nil
        authenticatedProfiles = []
    }
}

private extension YggdrasilAuthService {
    func handleAuthorizationError(_ error: OAuth2AuthorizationError) {
        let message: String
        switch error {
        case .invalidCallbackURL:
            AppLog.common.error("Invalid Yggdrasil callback URL")
            message = "yggdrasil.error.invalid_callback_url".localized()
        case .missingAuthorizationCode:
            AppLog.common.error("No Yggdrasil authorization code received")
            message = "yggdrasil.error.no_auth_code".localized()
        case let .authorizationFailed(description):
            AppLog.common.error("Yggdrasil authorization failed: \(description)")
            message = description
        case let .sessionFailed(description):
            AppLog.common.error("Yggdrasil login failed: \(description)")
            message = "yggdrasil.error.login_failed_retry".localized()
        }
        authState = .error(message)
        isLoading = false
    }

    func handleAuthorizationCode(_ code: String, server: YggdrasilServerConfig, pkce: OAuth2PKCE?) async {
        authState = .processing

        do {
            let token = try await exchangeCodeForToken(code: code, server: server, codeVerifier: pkce?.verifier)
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            let candidates = try await fetchProfileList(
                accessToken: token.accessToken,
                server: server,
                idToken: token.idToken,
            )

            let accessToken = token.accessToken
            let refreshToken = token.refreshToken ?? ""

            guard !candidates.isEmpty else {
                throw GlobalError.validation(
                    i18nKey: "error.validation.yggdrasil_no_profiles",
                    level: .notification,
                    message: "Yggdrasil returned 0 player profiles for server \(server.baseURL.absoluteString)",
                )
            }

            if candidates.count > 1 {
                AppLog.common.info("Yggdrasil returned multiple player profiles, defaulting to the first one: \(candidates[0].name)")
            }

            let profiles = candidates.map { c in
                YggdrasilProfile(
                    id: c.id,
                    name: c.name,
                    skins: c.skins,
                    capes: c.capes,
                    accessToken: accessToken,
                    refreshToken: refreshToken,
                    serverBaseURL: server.baseURL.absoluteString,
                )
            }

            authenticatedProfiles = profiles
            isLoading = false
            authState = .authenticated(profile: profiles[0])
        } catch {
            let globalError = GlobalError.from(error)
            AppLog.common.error("Yggdrasil authentication failed: \(globalError.localizedDescription)")
            isLoading = false
            authState = .error(globalError.localizedDescription)
        }
    }
}
