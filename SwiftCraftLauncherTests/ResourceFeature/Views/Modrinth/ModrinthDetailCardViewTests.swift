//
//  ModrinthDetailCardViewTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import XCTest

final class ModrinthDetailCardViewTests: XCTestCase {
    func testDisplayFileName_nonServerQuery_returnsRawName() {
        XCTAssertEqual(
            ModrinthDetailCardView.displayFileName("play.example.com|5|20", query: "mod"),
            "play.example.com|5|20",
        )
    }

    func testDisplayFileName_serverQuery_returnsAddressOnly() {
        XCTAssertEqual(
            ModrinthDetailCardView.displayFileName("play.example.com|5|20", query: ResourceType.minecraftJavaServer.rawValue),
            "play.example.com",
        )
    }

    func testDisplayFileName_serverQueryWithoutPlayers_returnsAddress() {
        XCTAssertEqual(
            ModrinthDetailCardView.displayFileName("play.example.com", query: ResourceType.minecraftJavaServer.rawValue),
            "play.example.com",
        )
    }

    func testDisplayFileName_serverQueryWithEmptyAddress_fallsBackToRawName() {
        XCTAssertEqual(
            ModrinthDetailCardView.displayFileName(" |5|20", query: ResourceType.minecraftJavaServer.rawValue),
            " |5|20",
        )
    }

    func testUsesPlaceholderIcon_localAndFileIds() {
        XCTAssertTrue(ModrinthDetailCardView.usesPlaceholderIcon(projectId: "local_abc"))
        XCTAssertTrue(ModrinthDetailCardView.usesPlaceholderIcon(projectId: "file_abc"))
        XCTAssertFalse(ModrinthDetailCardView.usesPlaceholderIcon(projectId: "project-abc"))
    }

    func testShowsServerPopulationInfo_onlyForLocalServerResources() {
        let serverQuery = ResourceType.minecraftJavaServer.rawValue

        XCTAssertTrue(ModrinthDetailCardView.showsServerPopulationInfo(query: serverQuery, isServer: false))
        XCTAssertFalse(ModrinthDetailCardView.showsServerPopulationInfo(query: serverQuery, isServer: true))
        XCTAssertFalse(ModrinthDetailCardView.showsServerPopulationInfo(query: "mod", isServer: false))
    }
}
