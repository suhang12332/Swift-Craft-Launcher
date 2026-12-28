//
//  OfflineUserServerMapTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import XCTest

final class OfflineUserServerMapTests: XCTestCase {
    private let suiteName = "OfflineUserServerMapTests_\(UUID().uuidString)"
    private var defaults: UserDefaults?

    private func makeProfile(
        id: String = UUID().uuidString,
        name: String = "TestPlayer",
        serverBaseURL: String = "https://littleskin.cn/api",
    ) -> YggdrasilProfile {
        YggdrasilProfile(
            id: id,
            name: name,
            skins: [],
            capes: nil,
            accessToken: "token-\(id)",
            refreshToken: "refresh-\(id)",
            serverBaseURL: serverBaseURL,
        )
    }

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults?.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    // NOTE: OfflineUserServerMap uses UserDefaults.standard internally.
    // These tests verify the public API behavior; they run against the real
    // standard UserDefaults and are isolated by unique user IDs.

    func testServerKey_noMapping_returnsNil() async {
        let userId = "no-mapping-\(UUID().uuidString)"
        XCTAssertNil(OfflineUserServerMap.serverKey(for: userId))
    }

    func testSetServer_thenServerKey_returnsSameValue() async {
        let userId = "round-trip-\(UUID().uuidString)"
        let profile = makeProfile(id: userId, serverBaseURL: "https://littleskin.cn/api")
        await OfflineUserServerMap.setServer(profile)

        XCTAssertEqual(OfflineUserServerMap.serverKey(for: userId), profile)

        await OfflineUserServerMap.removeServer(for: userId)
    }

    func testRemoveServer_existingMapping_returnsNil() async {
        let userId = "remove-\(UUID().uuidString)"
        let profile = makeProfile(id: userId, serverBaseURL: "https://myserver.com")
        await OfflineUserServerMap.setServer(profile)
        await OfflineUserServerMap.removeServer(for: userId)

        XCTAssertNil(OfflineUserServerMap.serverKey(for: userId))
    }

    func testRemoveServer_nonExistingMapping_noop() async {
        let userId = "remove-nonexist-\(UUID().uuidString)"
        await OfflineUserServerMap.removeServer(for: userId)
        XCTAssertNil(OfflineUserServerMap.serverKey(for: userId))
    }

    func testMultipleUsers_independentMappings() async {
        let userA = "multi-a-\(UUID().uuidString)"
        let userB = "multi-b-\(UUID().uuidString)"
        let profileA = makeProfile(id: userA, serverBaseURL: "https://serverA.com")
        let profileB = makeProfile(id: userB, serverBaseURL: "https://serverB.com")

        await OfflineUserServerMap.setServer(profileA)
        await OfflineUserServerMap.setServer(profileB)

        XCTAssertEqual(OfflineUserServerMap.serverKey(for: userA), profileA)
        XCTAssertEqual(OfflineUserServerMap.serverKey(for: userB), profileB)

        await OfflineUserServerMap.removeServer(for: userA)
        XCTAssertNil(OfflineUserServerMap.serverKey(for: userA))
        XCTAssertEqual(OfflineUserServerMap.serverKey(for: userB), profileB)

        await OfflineUserServerMap.removeServer(for: userB)
    }

    func testRemoveOneUser_doesNotAffectOther() async {
        let userA = "iso-a-\(UUID().uuidString)"
        let userB = "iso-b-\(UUID().uuidString)"
        let profileA = makeProfile(id: userA, serverBaseURL: "https://s1.com")
        let profileB = makeProfile(id: userB, serverBaseURL: "https://s2.com")

        await OfflineUserServerMap.setServer(profileA)
        await OfflineUserServerMap.setServer(profileB)

        await OfflineUserServerMap.removeServer(for: userA)

        XCTAssertNil(OfflineUserServerMap.serverKey(for: userA))
        XCTAssertEqual(OfflineUserServerMap.serverKey(for: userB), profileB)

        await OfflineUserServerMap.removeServer(for: userB)
    }

    func testSetServer_specialCharacters() async {
        let userId = "special-\(UUID().uuidString)"
        let profile = makeProfile(id: userId, serverBaseURL: "https://littleskin.cn/api")
        await OfflineUserServerMap.setServer(profile)

        XCTAssertEqual(OfflineUserServerMap.serverKey(for: userId)?.serverBaseURL, "https://littleskin.cn/api")

        await OfflineUserServerMap.removeServer(for: userId)
    }

    func testSetServer_emptyServerKey() async {
        let userId = "empty-server-\(UUID().uuidString)"
        let profile = makeProfile(id: userId, serverBaseURL: "")
        await OfflineUserServerMap.setServer(profile)

        XCTAssertEqual(OfflineUserServerMap.serverKey(for: userId)?.serverBaseURL, "")

        await OfflineUserServerMap.removeServer(for: userId)
    }

    func testServerKey_longUserId() async {
        let userId = String(repeating: "a", count: 1000)
        let profile = makeProfile(id: userId, serverBaseURL: "https://server.com")
        await OfflineUserServerMap.setServer(profile)
        XCTAssertEqual(OfflineUserServerMap.serverKey(for: userId), profile)
        await OfflineUserServerMap.removeServer(for: userId)
    }

    func testSetServer_emptyUserId() async {
        let profile = makeProfile(id: "", serverBaseURL: "https://server.com")
        await OfflineUserServerMap.setServer(profile)
        XCTAssertEqual(OfflineUserServerMap.serverKey(for: ""), profile)
        await OfflineUserServerMap.removeServer(for: "")
    }
}
