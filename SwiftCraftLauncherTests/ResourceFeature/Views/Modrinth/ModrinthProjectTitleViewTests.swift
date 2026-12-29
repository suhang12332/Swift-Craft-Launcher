//
//  ModrinthProjectTitleViewTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import MinecraftServerKit
@testable import SwiftCraftLauncher
import XCTest

@MainActor
final class ModrinthProjectTitleViewTests: XCTestCase {
    private func makeDetail(
        downloads: Int = 1234,
        followers: Int = 56,
        fileName: String? = nil,
        iconUrl: String? = nil,
        categories: [String] = ["adventure", "fabric"],
    ) -> ModrinthProjectDetail {
        ModrinthProjectDetail(
            slug: "test-mod",
            title: "Test Mod",
            description: "A test mod description",
            categories: categories,
            clientSide: "required",
            serverSide: "optional",
            body: "",
            additionalCategories: nil,
            issuesUrl: nil,
            sourceUrl: nil,
            wikiUrl: nil,
            discordUrl: nil,
            projectType: "mod",
            downloads: downloads,
            iconUrl: iconUrl,
            id: "project-id",
            team: "team-id",
            published: Date(timeIntervalSince1970: 0),
            updated: Date(timeIntervalSince1970: 0),
            followers: followers,
            license: nil,
            versions: [],
            gameVersions: [],
            loaders: [],
            type: nil,
            fileName: fileName,
        )
    }

    func testProjectDetail_withoutFileName_showsDownloadAndFollowerCounts() {
        let detail = makeDetail(downloads: 1234, followers: 56)
        let view = ModrinthProjectTitleView(projectDetail: detail)

        XCTAssertEqual(view.title, "Test Mod")
        XCTAssertEqual(view.description, "A test mod description")
        XCTAssertEqual(view.infoItems.map(\.text), [
            ModrinthProject.formatNumber(1234),
            ModrinthProject.formatNumber(56),
        ])
        XCTAssertEqual(view.tags, ["adventure", "fabric"])
        if case .standard = view.style {} else {
            XCTFail("Expected standard style")
        }
        if case let .asyncImage(url) = view.icon {
            XCTAssertNil(url)
        } else {
            XCTFail("Expected async image icon")
        }
    }

    func testProjectDetail_emptyFileName_fallsBackToCounts() {
        let detail = makeDetail(fileName: "")
        let view = ModrinthProjectTitleView(projectDetail: detail)

        XCTAssertEqual(view.infoItems.map(\.text), [
            ModrinthProject.formatNumber(detail.downloads),
            ModrinthProject.formatNumber(detail.followers),
        ])
    }

    func testProjectDetail_serverFileName_parsesAddressAndPlayers() {
        let detail = makeDetail(fileName: "play.example.com|5|20")
        let view = ModrinthProjectTitleView(projectDetail: detail)

        XCTAssertEqual(view.infoItems.map(\.text), ["play.example.com", "5 / 20"])
    }

    func testProjectDetail_serverFileNameWithoutPlayers_showsAddressOnly() {
        let detail = makeDetail(fileName: "play.example.com")
        let view = ModrinthProjectTitleView(projectDetail: detail)

        XCTAssertEqual(view.infoItems.map(\.text), ["play.example.com"])
    }

    func testProjectDetail_detailStyleAndIconURL() {
        let detail = makeDetail(iconUrl: "https://cdn.modrinth.com/icon.png")
        let view = ModrinthProjectTitleView(projectDetail: detail, style: .detail)

        if case .detail = view.style {} else {
            XCTFail("Expected detail style")
        }
        if case let .asyncImage(url) = view.icon {
            XCTAssertEqual(url?.absoluteString, "https://cdn.modrinth.com/icon.png")
        } else {
            XCTFail("Expected async image icon")
        }
    }

    func testServerInit_includesPortPlayersAndVersion() {
        let info = MinecraftServerInfo(
            version: .init(name: "1.20.1"),
            players: .init(max: 20, online: 5),
            description: .init(text: "§aHello"),
        )
        let view = ModrinthProjectTitleView(
            serverName: "My Server",
            serverAddress: "play.example.com",
            serverPort: 25565,
            serverInfo: info,
        )

        XCTAssertEqual(view.title, "My Server")
        XCTAssertEqual(view.description, "Hello")
        XCTAssertEqual(view.infoItems.map(\.text), ["play.example.com:25565", "5 / 20"])
        XCTAssertEqual(view.tags, ["1.20.1"])
        if case .standard = view.style {} else {
            XCTFail("Expected standard style")
        }
    }

    func testServerInit_zeroPortAndNoPlayersOrVersion_omitsOptionalItems() {
        let info = MinecraftServerInfo(description: .init(text: "Plain"))
        let view = ModrinthProjectTitleView(
            serverName: "My Server",
            serverAddress: "play.example.com",
            serverPort: 0,
            serverInfo: info,
        )

        XCTAssertEqual(view.infoItems.map(\.text), ["play.example.com"])
        XCTAssertTrue(view.tags.isEmpty)
    }
}
