//
//  LitematicaModelsTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import XCTest

final class LitematicaModelsTests: XCTestCase {
    func testLitematicaInfo_init_defaults() {
        let info = LitematicaInfo(
            name: "Test Build",
            path: URL(fileURLWithPath: "/tmp/test.litematic"),
        )
        XCTAssertEqual(info.name, "Test Build")
        XCTAssertEqual(info.id, "test.litematic")
        XCTAssertNil(info.createdDate)
    }

    func testLitematicaInfo_init_createdDate() {
        let date = Date()
        let info = LitematicaInfo(
            name: "My Build",
            path: URL(fileURLWithPath: "/tmp/build.litematic"),
            createdDate: date,
        )
        XCTAssertEqual(info.name, "My Build")
        XCTAssertEqual(info.createdDate, date)
    }

    func testLitematicaInfo_equatable() {
        let a = LitematicaInfo(name: "Test", path: URL(fileURLWithPath: "/tmp/a.litematic"))
        let b = LitematicaInfo(name: "Test", path: URL(fileURLWithPath: "/tmp/a.litematic"))
        XCTAssertEqual(a, b)
    }

    func testLitematicaInfo_idFromPath() {
        let info = LitematicaInfo(
            name: "Build",
            path: URL(fileURLWithPath: "/some/deep/path/MyProject.litematic"),
        )
        XCTAssertEqual(info.id, "MyProject.litematic")
    }
}
