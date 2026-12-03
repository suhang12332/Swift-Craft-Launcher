//
//  AppCacheManagerTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import XCTest

final class AppCacheManagerTests: XCTestCase {
    private let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("AppCacheManagerTests-\(UUID().uuidString)")
    private let manager = AppCacheManager()

    override func setUpWithError() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testSetAndGet_storesValue() throws {
        try manager.set(namespace: "ns", key: "key", value: "value", directory: directory)

        XCTAssertEqual(
            manager.get(namespace: "ns", key: "key", as: String.self, directory: directory),
            "value",
        )
    }

    func testSet_overwritesExistingValue() throws {
        try manager.set(namespace: "ns", key: "key", value: "old", directory: directory)
        try manager.set(namespace: "ns", key: "key", value: "new", directory: directory)

        XCTAssertEqual(
            manager.get(namespace: "ns", key: "key", as: String.self, directory: directory),
            "new",
        )
    }

    func testGet_missingKey_returnsNil() {
        XCTAssertNil(
            manager.get(namespace: "ns", key: "missing", as: String.self, directory: directory),
        )
    }
}
