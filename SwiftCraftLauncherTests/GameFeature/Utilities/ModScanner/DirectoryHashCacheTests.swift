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

    override func setUpWithError() throws {
        try FileManager.default.createDirectory(at: mods, withIntermediateDirectories: true)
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
        let viaCanonicalPath = try await cache.hashes(in: canonical)
        XCTAssertEqual(viaCanonicalPath, initial)
        let directories = await cache.directories(under: root)
        XCTAssertEqual(directories, [canonical])

        try FileManager.default.removeItem(at: mods)
        let beforeEvent = try await cache.hashes(in: linkedMods)
        XCTAssertTrue(beforeEvent.isEmpty)
        await cache.directoryDidChange(canonical)
        try FileManager.default.createDirectory(at: mods, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: mods.path)
        let afterRecreation = await cache.directories(under: linkedMods)
        XCTAssertTrue(afterRecreation.isEmpty)
        let files = try await ModScanner.archiveFiles(in: linkedMods) ?? []
        XCTAssertTrue(files.isEmpty)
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
        let beforeLookup = await cache.directories(under: root)
        XCTAssertTrue(beforeLookup.isEmpty)

        _ = try await cache.hashes(in: mods)
        try Data([2]).write(to: file)
        await cache.directoryDidChange(mods)
        let refreshed = try await cache.hashes(in: mods)
        XCTAssertEqual(refreshed, [SHA1Calculator.sha1(of: Data([2]))])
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

    func testWorkspaceSwitchOnlyDiscardsAffectedDirectories() async throws {
        let other = root.appendingPathComponent("profile-other/mods", isDirectory: true)
        try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)
        _ = try await cache.hashes(in: mods)
        _ = try await cache.hashes(in: other)
        await cache.removeEntries(under: mods.deletingLastPathComponent())
        let remaining = await cache.directories(under: root)
        XCTAssertEqual(remaining.map(\.path), [ModScanner.directoryKey(for: other)])
    }
}
