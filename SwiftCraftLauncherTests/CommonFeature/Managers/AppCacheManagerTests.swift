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

    func testSetBatch_storesAllEntries() throws {
        try manager.setBatch(
            namespace: "ns",
            entries: ["a": "1", "b": "2", "c": "3"],
            directory: directory,
        )

        XCTAssertEqual(manager.get(namespace: "ns", key: "a", as: String.self, directory: directory), "1")
        XCTAssertEqual(manager.get(namespace: "ns", key: "b", as: String.self, directory: directory), "2")
        XCTAssertEqual(manager.get(namespace: "ns", key: "c", as: String.self, directory: directory), "3")
    }

    func testSetBatch_mergesWithExistingEntries() throws {
        try manager.set(namespace: "ns", key: "keep", value: "old", directory: directory)
        try manager.set(namespace: "ns", key: "replace", value: "old", directory: directory)

        try manager.setBatch(
            namespace: "ns",
            entries: ["replace": "new", "added": "new"],
            directory: directory,
        )

        XCTAssertEqual(manager.get(namespace: "ns", key: "keep", as: String.self, directory: directory), "old")
        XCTAssertEqual(manager.get(namespace: "ns", key: "replace", as: String.self, directory: directory), "new")
        XCTAssertEqual(manager.get(namespace: "ns", key: "added", as: String.self, directory: directory), "new")
    }

    func testSetBatch_emptyEntries_doesNotCreateFile() throws {
        try manager.setBatch(namespace: "ns", entries: [String: String](), directory: directory)

        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.appendingPathComponent("ns.json").path))
    }
}
