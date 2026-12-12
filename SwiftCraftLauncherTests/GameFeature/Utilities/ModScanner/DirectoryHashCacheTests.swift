//
//  DirectoryHashCacheTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import XCTest

final class DirectoryHashCacheTests: XCTestCase {
    private let modsDirectory = URL(fileURLWithPath: "/tmp/DirectoryHashCacheTests/mods", isDirectory: true)
    private let shaderpacksDirectory = URL(fileURLWithPath: "/tmp/DirectoryHashCacheTests/shaderpacks", isDirectory: true)

    func testSetAndGet() async {
        let cache = ModScanner.DirectoryHashCache()
        await cache.set(["h1", "h2"], for: modsDirectory)

        let hashes = await cache.get(for: modsDirectory)
        XCTAssertEqual(hashes, ["h1", "h2"])
    }

    func testInsertUpdatesExistingEntry() async {
        let cache = ModScanner.DirectoryHashCache()
        await cache.set(["h1"], for: modsDirectory)
        await cache.insert("h2", for: modsDirectory)

        let hashes = await cache.get(for: modsDirectory)
        XCTAssertEqual(hashes, ["h1", "h2"])
    }

    func testInsertIsIgnoredWithoutInitialScan() async {
        let cache = ModScanner.DirectoryHashCache()
        await cache.insert("h1", for: modsDirectory)

        let hashes = await cache.get(for: modsDirectory)
        XCTAssertNil(hashes)
    }

    func testRemoveHash() async {
        let cache = ModScanner.DirectoryHashCache()
        await cache.set(["h1", "h2"], for: modsDirectory)
        await cache.remove("h1", for: modsDirectory)

        let hashes = await cache.get(for: modsDirectory)
        XCTAssertEqual(hashes, ["h2"])
    }

    func testRemoveEntriesUnderProfile() async {
        let cache = ModScanner.DirectoryHashCache()
        await cache.set(["h1"], for: modsDirectory)
        await cache.set(["h2"], for: shaderpacksDirectory)

        await cache.removeEntries(under: modsDirectory.deletingLastPathComponent())

        let mods = await cache.get(for: modsDirectory)
        let shaderpacks = await cache.get(for: shaderpacksDirectory)
        XCTAssertNil(mods)
        XCTAssertNil(shaderpacks)
    }

    func testRemovingWorkspaceKeepsOtherWorkspaces() async {
        let cache = ModScanner.DirectoryHashCache()
        let otherDirectory = URL(fileURLWithPath: "/tmp/DirectoryHashCacheTests-Other/mods", isDirectory: true)
        await cache.set(["h1"], for: modsDirectory)
        await cache.set(["h2"], for: shaderpacksDirectory)
        await cache.set(["h3"], for: otherDirectory)

        await cache.removeEntries(under: modsDirectory.deletingLastPathComponent())

        let mods = await cache.get(for: modsDirectory)
        let shaderpacks = await cache.get(for: shaderpacksDirectory)
        let otherMods = await cache.get(for: otherDirectory)
        XCTAssertNil(mods)
        XCTAssertNil(shaderpacks)
        XCTAssertEqual(otherMods, ["h3"])
    }
}
