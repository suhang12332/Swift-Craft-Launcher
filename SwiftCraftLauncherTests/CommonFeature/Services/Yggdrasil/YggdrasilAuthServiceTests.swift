//
//  YggdrasilAuthServiceTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import XCTest

@MainActor
final class YggdrasilAuthServiceTests: XCTestCase {
    private func makeServer() -> YggdrasilServerConfig {
        YggdrasilServerConfig(
            name: "LittleSkin",
            baseURL: URL.require("https://littleskin.cn/api/yggdrasil"),
            clientId: "client-id",
            redirectURI: URL.require("swift-craft-launcher://yggdrasil-callback"),
            authorizePath: "authserver/oauth2/authorize",
            tokenPath: "api/yggdrasil/oauth2/token",
            profilePath: "api/yggdrasil/oauth2/player",
            scope: "offline",
            parserId: .littleskin,
            token: "api/yggdrasil/oauth2/minecraft_token",
        )
    }

    private func makeProfile(id: String, name: String) -> YggdrasilProfile {
        YggdrasilProfile(
            id: id,
            name: name,
            skins: [],
            capes: nil,
            accessToken: "access",
            refreshToken: "refresh",
            serverBaseURL: "https://littleskin.cn/api/yggdrasil",
        )
    }

    func testSetServer_storesServerAndClearsProfiles() {
        let service = YggdrasilAuthService()
        let server = makeServer()
        service.authenticatedProfiles = [makeProfile(id: "1", name: "Alex")]

        service.setServer(server)

        XCTAssertEqual(service.currentServer, server)
        XCTAssertTrue(service.authenticatedProfiles.isEmpty)
    }

    func testSetServer_resetsAuthenticatedStateToIdle() {
        let service = YggdrasilAuthService()
        service.authState = .authenticated(profile: makeProfile(id: "1", name: "Alex"))

        service.setServer(makeServer())

        XCTAssertEqual(service.authState, .idle)
    }

    func testSetServer_keepsInProgressState() {
        let service = YggdrasilAuthService()
        service.authState = .waitingForBrowser

        service.setServer(makeServer())

        XCTAssertEqual(service.authState, .waitingForBrowser)
    }

    func testSelectAuthenticatedProfile_matchingId_updatesState() {
        let service = YggdrasilAuthService()
        let alex = makeProfile(id: "1", name: "Alex")
        let steve = makeProfile(id: "2", name: "Steve")
        service.authenticatedProfiles = [alex, steve]

        service.selectAuthenticatedProfile(id: "2")

        XCTAssertEqual(service.authState, .authenticated(profile: steve))
    }

    func testSelectAuthenticatedProfile_unknownId_keepsState() {
        let service = YggdrasilAuthService()
        service.authenticatedProfiles = [makeProfile(id: "1", name: "Alex")]
        service.authState = .idle

        service.selectAuthenticatedProfile(id: "missing")

        XCTAssertEqual(service.authState, .idle)
    }

    func testLogout_clearsAllState() {
        let service = YggdrasilAuthService()
        service.currentServer = makeServer()
        service.authenticatedProfiles = [makeProfile(id: "1", name: "Alex")]
        service.authState = .authenticated(profile: makeProfile(id: "1", name: "Alex"))

        service.logout()

        XCTAssertEqual(service.authState, .idle)
        XCTAssertNil(service.currentServer)
        XCTAssertTrue(service.authenticatedProfiles.isEmpty)
    }

    func testStartAuthentication_withoutServer_setsServerNotSelectedError() async {
        let service = YggdrasilAuthService()
        service.authenticatedProfiles = [makeProfile(id: "1", name: "Alex")]

        await service.startAuthentication()

        XCTAssertEqual(service.authState, .error("yggdrasil.error.server_not_selected".localized()))
        XCTAssertTrue(service.authenticatedProfiles.isEmpty)
    }

    func testHandleAuthorizationError_mapsErrors() {
        let service = YggdrasilAuthService()

        service.handleAuthorizationError(.invalidCallbackURL)
        XCTAssertEqual(service.authState, .error("yggdrasil.error.invalid_callback_url".localized()))

        service.handleAuthorizationError(.missingAuthorizationCode)
        XCTAssertEqual(service.authState, .error("yggdrasil.error.no_auth_code".localized()))

        service.handleAuthorizationError(.authorizationFailed("boom"))
        XCTAssertEqual(service.authState, .error("boom"))

        service.handleAuthorizationError(.sessionFailed("timeout"))
        XCTAssertEqual(service.authState, .error("yggdrasil.error.login_failed_retry".localized()))
    }
}
