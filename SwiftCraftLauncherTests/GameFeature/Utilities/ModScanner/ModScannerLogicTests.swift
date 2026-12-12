//
//  ModScannerLogicTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import XCTest

final class ModScannerLogicTests: XCTestCase {
    private let scanner = ModScanner()

    func testExtractGameName_standard() {
        let url = URL(fileURLWithPath: "/Users/user/.minecraft/games/MyGame/mods")
        XCTAssertEqual(ModScanner.extractGameName(from: url), "MyGame")
    }

    func testExtractGameName_simplePath() {
        let url = URL(fileURLWithPath: "/games/TestGame/mods")
        XCTAssertEqual(ModScanner.extractGameName(from: url), "TestGame")
    }

    func testExtractGameName_withSpaces() {
        let url = URL(fileURLWithPath: "/path/to/My Cool Game/mods")
        XCTAssertEqual(ModScanner.extractGameName(from: url), "My Cool Game")
    }

    func testExtractGameName_deepNested() {
        let url = URL(fileURLWithPath: "/a/b/c/d/mods")
        XCTAssertEqual(ModScanner.extractGameName(from: url), "d")
    }

    func testCalculatePageRange_singleItem() {
        let result = scanner.calculatePageRange(totalCount: 1, page: 1, pageSize: 10)
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.startIndex, 0)
        XCTAssertEqual(result?.endIndex, 1)
        XCTAssertFalse(result?.hasMore ?? true)
    }

    func testCalculatePageRange_exactPageSize() {
        let result = scanner.calculatePageRange(totalCount: 20, page: 1, pageSize: 20)
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.startIndex, 0)
        XCTAssertEqual(result?.endIndex, 20)
        XCTAssertFalse(result?.hasMore ?? true)
    }

    func testCalculatePageRange_pageOneOnly() {
        let result = scanner.calculatePageRange(totalCount: 5, page: 1, pageSize: 10)
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.startIndex, 0)
        XCTAssertEqual(result?.endIndex, 5)
        XCTAssertFalse(result?.hasMore ?? true)
    }

    func testCalculatePageRange_pageTwoWithRemainder() {
        let result = scanner.calculatePageRange(totalCount: 25, page: 2, pageSize: 10)
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.startIndex, 10)
        XCTAssertEqual(result?.endIndex, 20)
        XCTAssertTrue(result?.hasMore ?? false)
    }

    func testCalculatePageRange_lastPagePartial() {
        let result = scanner.calculatePageRange(totalCount: 25, page: 3, pageSize: 10)
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.startIndex, 20)
        XCTAssertEqual(result?.endIndex, 25)
        XCTAssertFalse(result?.hasMore ?? true)
    }

    func testCalculatePageRange_negativePage() {
        let result = scanner.calculatePageRange(totalCount: 10, page: -1, pageSize: 5)
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.startIndex, 0)
        XCTAssertEqual(result?.endIndex, 5)
    }

    func testCalculatePageRange_negativePageSize() {
        let result = scanner.calculatePageRange(totalCount: 10, page: 1, pageSize: -1)
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.startIndex, 0)
        XCTAssertEqual(result?.endIndex, 1)
    }

    func testDirectoryListingFiltersArchiveExtensions() async throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        for name in ["a.jar", "b.zip", "c.disable", "d.txt", "e.jar.gz"] {
            try Data().write(to: directory.appendingPathComponent(name))
        }

        let files = try await ModScanner.archiveFiles(in: directory) ?? []
        XCTAssertEqual(
            files.map(\.lastPathComponent).sorted(),
            ["a.jar", "b.zip", "c.disable"],
        )
    }

    func testDirectoryListingDistinguishesMissingDirectory() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("missing-\(UUID().uuidString)", isDirectory: true)

        let files = try await ModScanner.archiveFiles(in: directory)
        XCTAssertNil(files)
    }

    func testDirectListingReflectsDiskBeforeHashRefresh() async throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let cache = DIContainer.shared.core.directoryHashCache
        addTeardownBlock { await cache.removeEntries(under: directory) }
        let first = directory.appendingPathComponent("a.jar")
        try Data([1]).write(to: first)
        let initial = try await ModScanner.archiveFiles(in: directory) ?? []
        let indexed = await cache.directories(under: directory)
        XCTAssertEqual(initial.map(\.lastPathComponent), ["a.jar"])
        XCTAssertTrue(indexed.isEmpty)

        let hashes = try await cache.hashes(in: directory)
        XCTAssertEqual(hashes, [SHA1Calculator.sha1(of: Data([1]))])
        try Data([2]).write(to: directory.appendingPathComponent("b.zip"))
        let beforeEvent = try await ModScanner.archiveFiles(in: directory) ?? []
        XCTAssertEqual(beforeEvent.map(\.lastPathComponent).sorted(), ["a.jar", "b.zip"])
        try FileManager.default.removeItem(at: first)
        let remaining = try await ModScanner.archiveFiles(in: directory) ?? []
        XCTAssertEqual(remaining.map(\.lastPathComponent), ["b.zip"])
        let cached = try await cache.hashes(in: directory)
        XCTAssertEqual(cached, hashes)
    }

    private func makeTemporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("ModScannerSnapshotTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
