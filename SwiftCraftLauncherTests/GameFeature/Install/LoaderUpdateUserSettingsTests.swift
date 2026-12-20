//
//  LoaderUpdateUserSettingsTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import XCTest

final class LoaderUpdateUserSettingsTests: XCTestCase {
    func testMergingLatestUserSettingsKeepsJavaAndMemoryEdits() {
        let snapshot = makeInfo()
        var finalized = makeInfo()
        finalized.modVersion = "0.15.11"
        finalized.javaPath = "/resolved/bin/java"
        finalized.launchCommand = ["resolved"]
        finalized.javaVersion = 21
        finalized.mainClass = "net.fabricmc.loader.impl.launch.knot.KnotClient"

        let editedAt = Date(timeIntervalSince1970: 1_700_000_100)
        var latest = makeInfo()
        latest.gameIcon = "new-icon"
        latest.lastPlayed = editedAt
        latest.javaPath = "/user/bin/java"
        latest.customJvmArguments = "-Dnew=1"
        latest.garbageCollector = "g1gc"
        latest.optimizationPreset = "maximum"
        latest.xms = 2048
        latest.xmx = 8192
        latest.environmentVariables = "NEW=1"

        let merged = GameInstaller.mergingLatestUserSettings(
            into: finalized,
            snapshot: snapshot,
            latest: latest,
        )

        XCTAssertEqual(merged.javaPath, "/user/bin/java")
        XCTAssertEqual(merged.xms, 2048)
        XCTAssertEqual(merged.xmx, 8192)
        XCTAssertEqual(merged.customJvmArguments, "-Dnew=1")
        XCTAssertEqual(merged.garbageCollector, "g1gc")
        XCTAssertEqual(merged.optimizationPreset, "maximum")
        XCTAssertEqual(merged.environmentVariables, "NEW=1")
        XCTAssertEqual(merged.gameIcon, "new-icon")
        XCTAssertEqual(merged.lastPlayed, editedAt)
        XCTAssertEqual(merged.modVersion, "0.15.11")
        XCTAssertEqual(merged.launchCommand, ["resolved"])
        XCTAssertEqual(merged.mainClass, "net.fabricmc.loader.impl.launch.knot.KnotClient")
        XCTAssertEqual(merged.javaVersion, 21)
    }

    func testMergingLatestUserSettingsKeepsResolvedJavaWhenPathUnchanged() {
        let snapshot = makeInfo()
        var finalized = makeInfo()
        finalized.javaPath = "/resolved/bin/java"
        finalized.javaVersion = 21
        var latest = makeInfo()
        latest.xms = 4096
        latest.xmx = 8192

        let merged = GameInstaller.mergingLatestUserSettings(
            into: finalized,
            snapshot: snapshot,
            latest: latest,
        )

        XCTAssertEqual(merged.javaPath, "/resolved/bin/java")
        XCTAssertEqual(merged.xms, 4096)
        XCTAssertEqual(merged.xmx, 8192)
    }

    func testMergingLatestUserSettingsReturnsFinalizedWhenLatestIsNil() {
        var finalized = makeInfo()
        finalized.modVersion = "0.15.11"
        finalized.javaPath = "/resolved/bin/java"
        finalized.xms = 1024
        finalized.xmx = 2048

        let merged = GameInstaller.mergingLatestUserSettings(
            into: finalized,
            snapshot: makeInfo(),
            latest: nil,
        )

        XCTAssertEqual(merged, finalized)
    }

    private func makeInfo() -> GameVersionInfo {
        GameVersionInfo(
            id: "game-id",
            gameName: "Instance",
            gameIcon: "icon",
            gameVersion: "1.20.1",
            assetIndex: "5",
            modLoader: "fabric",
            lastPlayed: Date(timeIntervalSince1970: 1_700_000_000),
            javaPath: "/instance/bin/java",
            xms: 512,
            xmx: 1024,
        )
    }
}
