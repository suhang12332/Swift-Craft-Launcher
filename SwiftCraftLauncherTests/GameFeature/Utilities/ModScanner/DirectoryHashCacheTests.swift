//
//  DirectoryHashCacheTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import XCTest

final class DirectoryHashCacheTests: XCTestCase {
    private let root = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
        .appendingPathComponent(UUID().uuidString, isDirectory: true)
    private var mods: URL { root.appendingPathComponent("profile/mods", isDirectory: true) }
    private let cache = ModScanner.DirectoryHashCache()

    override func setUp() async throws {
        try FileManager.default.createDirectory(at: mods, withIntermediateDirectories: true)
        await cache.setWatchedRootKey(ModScanner.directoryKey(for: root))
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: root)
    }

    func testColdLookupFindsExistingFilesAndRetainsDuplicateUntilLastCopyIsRemoved() async throws {
        let first = mods.appendingPathComponent("a.jar")
        let second = mods.appendingPathComponent("b.jar.disable")
        try Data([1, 2, 3]).write(to: first)
        try FileManager.default.copyItem(at: first, to: second)
        let expected: Set<String> = [try SHA1Calculator.sha1(ofFileAt: first)]

        let initial = try await cache.hashes(in: mods)
        XCTAssertEqual(initial, expected)
        try FileManager.default.removeItem(at: first)
        let remaining = try await cache.hashes(in: mods, mode: .full)
        XCTAssertEqual(remaining, expected)
        try FileManager.default.removeItem(at: second)
        let final = try await cache.hashes(in: mods, mode: .full)
        XCTAssertTrue(final.isEmpty)
    }

    func testAtomicReplacementWithSameSizeAndTimestampIsRehashed() async throws {
        let file = mods.appendingPathComponent("a.jar")
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        try Data([1]).write(to: file)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: file.path)
        let old = try await cache.hashes(in: mods)
        try Data([2]).write(to: file, options: .atomic)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: file.path)
        let updated = try await cache.hashes(in: mods, mode: .full)
        XCTAssertNotEqual(old, updated)
        XCTAssertEqual(updated, [try SHA1Calculator.sha1(ofFileAt: file)])
    }

    func testRemovalViaAliasClearsSnapshotBeforeRecreation() async throws {
        let alias = root.appendingPathComponent("link", isDirectory: true)
        try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: mods.deletingLastPathComponent())
        let linkedMods = alias.appendingPathComponent("mods", isDirectory: true)
        let canonical = URL(fileURLWithPath: ModScanner.directoryKey(for: mods), isDirectory: true)
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        try Data([1]).write(to: mods.appendingPathComponent("a.jar"))
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: mods.path)
        let initial = try await cache.hashes(in: linkedMods)
        try Data([2]).write(to: mods.appendingPathComponent("b.jar"))
        let viaCanonicalPath = try await cache.hashes(in: canonical)
        XCTAssertEqual(viaCanonicalPath, initial)

        try FileManager.default.removeItem(at: mods)
        let beforeEvent = try await cache.hashes(in: linkedMods)
        XCTAssertTrue(beforeEvent.isEmpty)
        await cache.directoryDidChange(canonical)
        try FileManager.default.createDirectory(at: mods, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: mods.path)
        let afterRecreation = try await cache.hashes(in: linkedMods)
        XCTAssertTrue(afterRecreation.isEmpty)
    }

    func testEditWithRestoredTimestampThenRenameReplacesInstalledHash() async throws {
        let original = mods.appendingPathComponent("a.jar")
        let renamed = mods.appendingPathComponent("b.jar")
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        try Data([1]).write(to: original)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: original.path)
        _ = try await cache.hashes(in: mods)
        let file = try FileHandle(forWritingTo: original)
        try file.write(contentsOf: Data([2]))
        try file.close()
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: original.path)
        try FileManager.default.moveItem(at: original, to: renamed)
        await cache.directoryDidChange(mods)
        let updated = try await cache.hashes(in: mods)
        XCTAssertEqual(updated, [SHA1Calculator.sha1(of: Data([2]))])
    }

    func testOneDirectoryEventRefreshesAllChangesInTheBatch() async throws {
        let first = mods.appendingPathComponent("a.jar")
        let second = mods.appendingPathComponent("b.jar")
        try Data([1]).write(to: first)
        try Data([2]).write(to: second)
        let initial = try await cache.hashes(in: mods)

        try Data([3]).write(to: first, options: .atomic)
        try Data([4]).write(to: second)
        let beforeEvent = try await cache.hashes(in: mods)
        XCTAssertEqual(beforeEvent, initial)
        await cache.directoryDidChange(mods)
        let updated = try await cache.hashes(in: mods)
        XCTAssertEqual(updated, [SHA1Calculator.sha1(of: Data([3])), SHA1Calculator.sha1(of: Data([4]))])
    }

    func testFullRecoveryChecksContentsAfterInPlaceEdit() async throws {
        let file = mods.appendingPathComponent("a.jar")
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        try Data([1]).write(to: file)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: file.path)
        _ = try await cache.hashes(in: mods)
        try Data([2]).write(to: file)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: file.path)
        let recovered = try await cache.hashes(in: mods, mode: .full)
        XCTAssertEqual(recovered, [try SHA1Calculator.sha1(ofFileAt: file)])
    }

    func testDirectoryEventOnlyRebuildsAnExistingIndex() async throws {
        let file = mods.appendingPathComponent("a.jar")
        try Data([1]).write(to: file)
        await cache.directoryDidChange(mods)
        try Data([2]).write(to: file)
        let initial = try await cache.hashes(in: mods)
        XCTAssertEqual(initial, [SHA1Calculator.sha1(of: Data([2]))])

        try Data([3]).write(to: file)
        await cache.directoryDidChange(mods)
        let refreshed = try await cache.hashes(in: mods)
        XCTAssertEqual(refreshed, [SHA1Calculator.sha1(of: Data([3]))])
    }

    func testDisabledArchiveRemainsInstalledAndCanBeUpdated() async throws {
        let original = mods.appendingPathComponent("a.jar")
        let disabled = mods.appendingPathComponent("a.jar.disable")
        try Data([1]).write(to: original)
        let hash = try SHA1Calculator.sha1(ofFileAt: original)
        _ = try await cache.hashes(in: mods)
        try FileManager.default.moveItem(at: original, to: disabled)
        await cache.directoryDidChange(mods)
        let refreshed = try await cache.hashes(in: mods)
        XCTAssertEqual(refreshed, [hash])
        try Data([1, 2]).write(to: disabled)
        await cache.directoryDidChange(mods)
        let changed = try await cache.hashes(in: mods)
        XCTAssertEqual(changed, [SHA1Calculator.sha1(of: Data([1, 2]))])
    }

    func testAllWorkspaceGamesRetainHashesAcrossReads() async throws {
        let other = root.appendingPathComponent("profile-other/mods", isDirectory: true)
        try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)
        _ = try await cache.hashes(in: mods)
        _ = try await cache.hashes(in: other)
        let data = Data([1])
        try data.write(to: mods.appendingPathComponent("a.jar"))
        try data.write(to: other.appendingPathComponent("b.jar"))
        let selected = try await cache.hashes(in: mods, mode: .full)
        let unselected = try await cache.hashes(in: other, mode: .full)
        XCTAssertEqual(selected, [SHA1Calculator.sha1(of: data)])
        XCTAssertEqual(unselected, [SHA1Calculator.sha1(of: data)])

        // Cached values stay available after a read-only lookup of either game.
        let rereadMods = try await cache.hashes(in: mods)
        let rereadOther = try await cache.hashes(in: other)
        XCTAssertEqual(rereadMods, selected)
        XCTAssertEqual(rereadOther, unselected)
    }

    func testWorkspaceSwitchClearsSnapshots() async throws {
        let file = mods.appendingPathComponent("a.jar")
        try Data([1]).write(to: file)
        _ = try await cache.hashes(in: mods)

        let otherRoot = root.appendingPathComponent("other-workspace", isDirectory: true)
        try FileManager.default.createDirectory(at: otherRoot, withIntermediateDirectories: true)
        await cache.setWatchedRootKey(ModScanner.directoryKey(for: otherRoot))

        try FileManager.default.removeItem(at: file)
        let refreshed = try await cache.hashes(in: mods)
        XCTAssertTrue(refreshed.isEmpty)
    }

    func testReturningToWorkspaceReadsChangesMadeWhileAway() async throws {
        let file = mods.appendingPathComponent("a.jar")
        try Data([1]).write(to: file)
        _ = try await cache.hashes(in: mods)
        await cache.setWatchedRootKey(nil)
        _ = try await cache.hashes(in: mods, mode: .full)
        try Data([2]).write(to: file)
        let global = try await cache.hashes(in: mods)
        XCTAssertEqual(global, [SHA1Calculator.sha1(of: Data([2]))])

        try Data([3]).write(to: file)
        await cache.setWatchedRootKey(ModScanner.directoryKey(for: root))
        let reselected = try await cache.hashes(in: mods)
        XCTAssertEqual(reselected, [SHA1Calculator.sha1(of: Data([3]))])
    }
}
