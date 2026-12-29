//
//  MinecraftAuthServiceTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import XCTest

@MainActor
final class MinecraftAuthServiceTests: XCTestCase {
    private func makeProfile() -> MinecraftProfileResponse {
        MinecraftProfileResponse(
            id: "uuid",
            name: "Steve",
            skins: [],
            capes: nil,
            accessToken: "access",
            authXuid: "xuid",
        )
    }

    func testBuildAuthorizationURL_containsExpectedQueryItems() throws {
        let service = MinecraftAuthService()
        let url = try XCTUnwrap(service.buildAuthorizationURL())
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let items = Dictionary(
            (components.queryItems ?? []).compactMap { item -> (String, String)? in
                guard let value = item.value else { return nil }
                return (item.name, value)
            },
            uniquingKeysWith: { _, new in new },
        )

        XCTAssertEqual(components.scheme, URLConfig.API.Authentication.authorize.scheme)
        XCTAssertEqual(components.host, URLConfig.API.Authentication.authorize.host)
        XCTAssertEqual(items["client_id"], service.clientId)
        XCTAssertEqual(items["response_type"], "code")
        XCTAssertEqual(items["redirect_uri"], URLConfig.API.Authentication.redirectUri.absoluteString)
        XCTAssertEqual(items["response_mode"], "query")
        XCTAssertEqual(items["scope"], service.scope)
        XCTAssertEqual(items["prompt"], "select_account")
        XCTAssertFalse(try XCTUnwrap(items["state"]).isEmpty)
    }

    func testBuildAuthorizationURL_generatesUniqueState() throws {
        let service = MinecraftAuthService()
        let first = try XCTUnwrap(URLComponents(url: XCTUnwrap(service.buildAuthorizationURL()), resolvingAgainstBaseURL: false))
        let second = try XCTUnwrap(URLComponents(url: XCTUnwrap(service.buildAuthorizationURL()), resolvingAgainstBaseURL: false))
        let firstState = first.queryItems?.first { $0.name == "state" }?.value
        let secondState = second.queryItems?.first { $0.name == "state" }?.value

        XCTAssertNotNil(firstState)
        XCTAssertNotEqual(firstState, secondState)
    }

    func testHandleAuthorizationError_mapsErrors() {
        let service = MinecraftAuthService()

        service.handleAuthorizationError(.invalidCallbackURL)
        XCTAssertEqual(service.authState, .error("minecraft.auth.error.invalid_callback_url".localized()))

        service.handleAuthorizationError(.missingAuthorizationCode)
        XCTAssertEqual(service.authState, .error("minecraft.auth.error.no_authorization_code".localized()))

        service.handleAuthorizationError(.authorizationFailed("boom"))
        XCTAssertEqual(service.authState, .error("Authorization failed: boom"))

        service.handleAuthorizationError(.sessionFailed("timeout"))
        XCTAssertEqual(service.authState, .error("minecraft.auth.error.authentication_failed".localized()))
    }

    func testLogout_resetsStateAndIssue() {
        let service = MinecraftAuthService()
        service.authState = .authenticated(profile: makeProfile())
        service.authenticationIssue = .notPurchased

        service.logout()

        XCTAssertEqual(service.authState, .idle)
        XCTAssertNil(service.authenticationIssue)
    }

    func testClearAuthenticationData_resetsStateAndIssue() {
        let service = MinecraftAuthService()
        service.authState = .error("failure")
        service.authenticationIssue = .profileMissing

        service.clearAuthenticationData()

        XCTAssertEqual(service.authState, .idle)
        XCTAssertNil(service.authenticationIssue)
    }
}
