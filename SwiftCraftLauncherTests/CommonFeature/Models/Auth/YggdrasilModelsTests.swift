//
//  YggdrasilModelsTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import XCTest

final class YggdrasilModelsTests: XCTestCase {
    func testParserID_rawValues() {
        XCTAssertEqual(YggdrasilProfileParserID.littleskin.rawValue, "littleskin")
        XCTAssertEqual(YggdrasilProfileParserID.mua.rawValue, "mua")
        XCTAssertEqual(YggdrasilProfileParserID.ely.rawValue, "ely")
    }

    func testParserID_allCases() {
        XCTAssertEqual(YggdrasilProfileParserID.allCases.count, 3)
    }

    func testParserID_id() {
        XCTAssertEqual(YggdrasilProfileParserID.littleskin.id, "littleskin")
        XCTAssertEqual(YggdrasilProfileParserID.mua.id, "mua")
        XCTAssertEqual(YggdrasilProfileParserID.ely.id, "ely")
    }

    func testParserID_codable_roundTrip() throws {
        let enc = JSONEncoder()
        let dec = JSONDecoder()
        for parserID in YggdrasilProfileParserID.allCases {
            let data = try enc.encode(parserID)
            let decoded = try dec.decode(YggdrasilProfileParserID.self, from: data)
            XCTAssertEqual(decoded, parserID)
        }
    }

    func testServerConfig_init_defaults() {
        let config = YggdrasilServerConfig(
            name: "test",
            baseURL: URL.require("https://littleskin.cn"),
            redirectURI: URL.require("https://example.com/callback"),
            authorizePath: "/oauth/authorize",
            tokenPath: "/oauth/token",
            profilePath: "/api/profile",
            scope: "openid",
            parserId: .littleskin,
            token: "/api/yggdrasil/authserver/oauth",
        )

        XCTAssertEqual(config.name, "test")
        XCTAssertNil(config.clientId)
        XCTAssertNil(config.clientSecret)
        XCTAssertFalse(config.usesPKCE)
        XCTAssertEqual(config.scope, "openid")
    }

    func testServerConfig_init_allParams() {
        let config = YggdrasilServerConfig(
            name: "LittleSkin",
            baseURL: URL.require("https://littleskin.cn"),
            clientId: "1181",
            clientSecret: "secret",
            usesPKCE: true,
            redirectURI: URL.require("https://example.com/callback"),
            authorizePath: "/oauth/authorize",
            tokenPath: "/oauth/token",
            profilePath: "/api/profile",
            scope: "openid",
            parserId: .littleskin,
            token: "/api/yggdrasil/authserver/oauth",
        )

        XCTAssertEqual(config.name, "LittleSkin")
        XCTAssertEqual(config.clientId, "1181")
        XCTAssertEqual(config.clientSecret, "secret")
        XCTAssertTrue(config.usesPKCE)
        XCTAssertEqual(config.parserId, .littleskin)
    }

    func testServerConfig_scope_trimsWhitespace() {
        let config = YggdrasilServerConfig(
            name: "Test",
            baseURL: URL.require("https://example.com"),
            redirectURI: URL.require("https://example.com/callback"),
            authorizePath: "/auth",
            tokenPath: "/token",
            profilePath: "/profile",
            scope: "  openid  ",
            parserId: .mua,
            token: "/token/path",
        )

        XCTAssertEqual(config.scope, "openid")
    }

    func testServerConfig_authorizeURL() {
        let config = YggdrasilServerConfig(
            name: "LittleSkin",
            baseURL: URL.require("https://littleskin.cn"),
            redirectURI: URL.require("https://example.com/callback"),
            authorizePath: "/oauth/authorize",
            tokenPath: "/oauth/token",
            profilePath: "/api/profile",
            scope: "openid",
            parserId: .littleskin,
            token: "/api/yggdrasil/authserver/oauth",
        )

        let url = config.authorizeURL
        XCTAssertTrue(url.absoluteString.contains("/oauth/authorize"))
    }

    func testServerConfig_authorizationURL_pkce() throws {
        let config = YggdrasilServerConfig(
            name: "Test",
            baseURL: URL.require("https://example.com"),
            clientId: "id",
            redirectURI: URL.require("test://callback"),
            authorizePath: "/auth",
            tokenPath: "/token",
            profilePath: "/profile",
            scope: "openid",
            parserId: .ely,
            token: "/token/path",
        )
        let pkce = OAuth2PKCE(verifier: "verifier", challenge: "challenge")

        let withoutPKCE = try XCTUnwrap(config.authorizationURL())
        let withoutItems = URLComponents(url: withoutPKCE, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertNil(withoutItems.first { $0.name == "code_challenge" })
        XCTAssertNil(withoutItems.first { $0.name == "code_challenge_method" })

        let withPKCE = try XCTUnwrap(config.authorizationURL(pkce: pkce))
        let withItems = URLComponents(url: withPKCE, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(withItems.first { $0.name == "code_challenge" }?.value, "challenge")
        XCTAssertEqual(withItems.first { $0.name == "code_challenge_method" }?.value, "S256")
    }

    func testServerConfig_tokenURL() {
        let config = YggdrasilServerConfig(
            name: "LittleSkin",
            baseURL: URL.require("https://littleskin.cn"),
            redirectURI: URL.require("https://example.com/callback"),
            authorizePath: "/oauth/authorize",
            tokenPath: "/oauth/token",
            profilePath: "/api/profile",
            scope: "openid",
            parserId: .littleskin,
            token: "/api/yggdrasil/authserver/oauth",
        )

        let url = config.tokenURL
        XCTAssertTrue(url.absoluteString.contains("/oauth/token"))
    }

    func testServerConfig_profileURL() {
        let config = YggdrasilServerConfig(
            name: "LittleSkin",
            baseURL: URL.require("https://littleskin.cn"),
            redirectURI: URL.require("https://example.com/callback"),
            authorizePath: "/oauth/authorize",
            tokenPath: "/oauth/token",
            profilePath: "/api/profile",
            scope: "openid",
            parserId: .littleskin,
            token: "/api/yggdrasil/authserver/oauth",
        )

        let url = config.profileURL(for: nil)
        XCTAssertTrue(url.absoluteString.contains("/api/profile"))
    }

    func testServerConfig_profileURL_withProfileId_appendsComponent() {
        let config = YggdrasilServerConfig(
            name: "Mua",
            baseURL: URL.require("https://skin.mualliance.ltd"),
            redirectURI: URL.require("com.su.code.swiftcraftlauncher://oauth"),
            authorizePath: "/open/auth",
            tokenPath: "/open/token",
            profilePath: "/api/yggdrasil/sessionserver/session/minecraft/profile",
            scope: "openid",
            parserId: .mua,
            token: "/open/token",
        )

        XCTAssertEqual(
            config.profileURL(for: "abc123").absoluteString,
            "https://skin.mualliance.ltd/api/yggdrasil/sessionserver/session/minecraft/profile/abc123",
        )
    }

    func testServerConfig_equatable() {
        let a = YggdrasilServerConfig(
            name: "A",
            baseURL: URL.require("https://a.com"),
            redirectURI: URL.require("r"),
            authorizePath: "/a",
            tokenPath: "/t",
            profilePath: "/p",
            scope: "s",
            parserId: .littleskin,
            token: "/token",
        )
        let b = YggdrasilServerConfig(
            name: "A",
            baseURL: URL.require("https://a.com"),
            redirectURI: URL.require("r"),
            authorizePath: "/a",
            tokenPath: "/t",
            profilePath: "/p",
            scope: "s",
            parserId: .littleskin,
            token: "/token",
        )
        let c = YggdrasilServerConfig(
            name: "C",
            baseURL: URL.require("https://b.com"),
            redirectURI: URL.require("r"),
            authorizePath: "/a",
            tokenPath: "/t",
            profilePath: "/p",
            scope: "s",
            parserId: .littleskin,
            token: "/token",
        )

        XCTAssertEqual(a, b)
        XCTAssertNotEqual(a, c)
    }

    func testServerConfig_codable_roundTrip() throws {
        let original = YggdrasilServerConfig(
            name: "Test",
            baseURL: URL.require("https://test.com"),
            clientId: "id",
            clientSecret: "secret",
            usesPKCE: true,
            redirectURI: URL.require("https://test.com/callback"),
            authorizePath: "/auth",
            tokenPath: "/token",
            profilePath: "/profile",
            scope: "openid",
            parserId: .ely,
            token: "/token/path",
        )

        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(YggdrasilServerConfig.self, from: data)

        XCTAssertEqual(decoded.name, "Test")
        XCTAssertEqual(decoded.clientId, "id")
        XCTAssertTrue(decoded.usesPKCE)
        XCTAssertEqual(decoded.parserId, .ely)
    }

    func testServerConfig_hashable() {
        let a = YggdrasilServerConfig(
            name: "A",
            baseURL: URL.require("https://a.com"),
            redirectURI: URL.require("r"),
            authorizePath: "/a",
            tokenPath: "/t",
            profilePath: "/p",
            scope: "s",
            parserId: .littleskin,
            token: "/token",
        )
        let b = a
        var set = Set<YggdrasilServerConfig>()
        set.insert(a)
        set.insert(b)
        XCTAssertEqual(set.count, 1)
    }

    func testYggdrasilProfile_codable_roundTrip() throws {
        let original = YggdrasilProfile(
            id: "uuid-123",
            name: "TestPlayer",
            skins: [],
            capes: nil,
            accessToken: "token123",
            refreshToken: "refresh456",
            serverBaseURL: "https://littleskin.cn",
        )

        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(YggdrasilProfile.self, from: data)

        XCTAssertEqual(decoded.id, "uuid-123")
        XCTAssertEqual(decoded.name, "TestPlayer")
        XCTAssertEqual(decoded.accessToken, "token123")
        XCTAssertEqual(decoded.serverBaseURL, "https://littleskin.cn")
    }

    func testYggdrasilProfile_equatable() {
        let a = YggdrasilProfile(
            id: "id",
            name: "A",
            skins: [],
            capes: nil,
            accessToken: "at",
            refreshToken: "rt",
            serverBaseURL: "url",
        )
        let b = YggdrasilProfile(
            id: "id",
            name: "A",
            skins: [],
            capes: nil,
            accessToken: "at",
            refreshToken: "rt",
            serverBaseURL: "url",
        )
        XCTAssertEqual(a, b)
    }

    func testYggdrasilProfileCandidate_equatable() {
        let a = YggdrasilProfileCandidate(id: "id", name: "A", skins: [], capes: nil)
        let b = YggdrasilProfileCandidate(id: "id", name: "A", skins: [], capes: nil)
        let c = YggdrasilProfileCandidate(id: "other", name: "A", skins: [], capes: nil)

        XCTAssertEqual(a, b)
        XCTAssertNotEqual(a, c)
    }

    func testAuthState_idle() {
        let state = YggdrasilAuthState.idle
        XCTAssertEqual(state, .idle)
    }

    func testAuthState_waitingForBrowser() {
        let state = YggdrasilAuthState.waitingForBrowser
        XCTAssertEqual(state, .waitingForBrowser)
    }

    func testAuthState_processing() {
        let state = YggdrasilAuthState.processing
        XCTAssertEqual(state, .processing)
    }

    func testAuthState_authenticated() {
        let profile = YggdrasilProfile(
            id: "id",
            name: "A",
            skins: [],
            capes: nil,
            accessToken: "at",
            refreshToken: "rt",
            serverBaseURL: "url",
        )
        let state = YggdrasilAuthState.authenticated(profile: profile)
        if case let .authenticated(p) = state {
            XCTAssertEqual(p.id, "id")
        } else {
            XCTFail("Expected authenticated state")
        }
    }

    func testAuthState_error() {
        let state = YggdrasilAuthState.error("error message")
        XCTAssertEqual(state, .error("error message"))
    }

    func testAuthState_notEqual_differentCases() {
        XCTAssertNotEqual(YggdrasilAuthState.idle, YggdrasilAuthState.error("err"))
        XCTAssertNotEqual(YggdrasilAuthState.waitingForBrowser, YggdrasilAuthState.processing)
    }

    func testPresets_count() {
        let servers = Self.makeTestServers()
        XCTAssertEqual(servers.count, 3)
    }

    func testPresets_hasLittleSkin() {
        let servers = Self.makeTestServers()
        let names = servers.compactMap(\.name)
        XCTAssertTrue(names.contains("LittleSkin"))
    }

    func testPresets_hasMua() {
        let servers = Self.makeTestServers()
        let names = servers.compactMap(\.name)
        XCTAssertTrue(names.contains("Mua"))
    }

    func testPresets_hasEly() {
        let servers = Self.makeTestServers()
        let names = servers.compactMap(\.name)
        XCTAssertTrue(names.contains("Ely.By"))
    }

    func testPresets_parserIds() {
        let servers = Self.makeTestServers()
        let parserIds = servers.map(\.parserId)
        XCTAssertTrue(parserIds.contains(.littleskin))
        XCTAssertTrue(parserIds.contains(.mua))
        XCTAssertTrue(parserIds.contains(.ely))
    }

    private static func makeTestServers() -> [YggdrasilServerConfig] {
        [
            YggdrasilServerConfig(
                name: "LittleSkin",
                baseURL: URL.require("https://littleskin.cn"),
                clientId: "1181",
                clientSecret: nil,
                redirectURI: URL.require("swift-craft-launcher://auth"),
                authorizePath: "/oauth/authorize",
                tokenPath: "/oauth/token",
                profilePath: "/api/yggdrasil/sessionserver/session/minecraft/profile",
                scope: "Yggdrasil.MinecraftToken.Create Yggdrasil.PlayerProfiles.Read",
                parserId: .littleskin,
                token: "/api/yggdrasil/authserver/oauth",
            ),
            YggdrasilServerConfig(
                name: "Mua",
                baseURL: URL.require("https://skin.mualliance.ltd"),
                clientId: "34",
                clientSecret: nil,
                redirectURI: URL.require("swift-craft-launcher://auth"),
                authorizePath: "/oauth/authorize",
                tokenPath: "/oauth/token",
                profilePath: "/api/players",
                scope: "Player.Read User.Read",
                parserId: .mua,
                token: "/token",
            ),
            YggdrasilServerConfig(
                name: "Ely.By",
                baseURL: URL.require("https://account.ely.by"),
                clientId: "swift-craft-launcher",
                clientSecret: nil,
                redirectURI: URL.require("swift-craft-launcher://auth"),
                authorizePath: "/oauth2/v1",
                tokenPath: "/api/oauth2/v1/token",
                profilePath: "/api/account/v1/info",
                scope: "account_info",
                parserId: .ely,
                token: "/api/oauth2/v1/token",
            ),
        ]
    }
}
