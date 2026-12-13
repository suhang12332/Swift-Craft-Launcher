//
//  ModScannerDirectoryHashNotificationTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import XCTest

/// Unindexed directories notify directly; indexed directories compare installed SHA-1 sets.
final class ModScannerDirectoryHashNotificationTests: XCTestCase {
    private var temporaryDirectory: URL?
    private var repository: GameRepository?

    override func setUp() async throws {
        let directory = FileManager.default.temporaryDirectory
            .resolvingSymlinksInPath()
            .appendingPathComponent("HashNotificationTests-\(UUID().uuidString)", isDirectory: true)
        temporaryDirectory = directory
        try FileManager.default.createDirectory(
            at: modsDirectory,
            withIntermediateDirectories: true,
        )
        let repository = await GameRepository()
        self.repository = repository
        await repository.watchProfiles(at: profilesDirectory)
        await repository.setNotificationProfile(profileURL)
    }

    override func tearDown() async throws {
        await repository?.watchProfiles(at: nil)
        repository = nil
        if let temporaryDirectory {
            try? FileManager.default.removeItem(at: temporaryDirectory)
        }
        temporaryDirectory = nil
    }

    private var testDirectory: URL {
        guard let temporaryDirectory else {
            preconditionFailure("setUpWithError must run before the test body")
        }
        return temporaryDirectory
    }

    private var profilesDirectory: URL {
        testDirectory.appendingPathComponent("profiles", isDirectory: true)
    }

    private var profileURL: URL {
        profilesDirectory.appendingPathComponent(testDirectory.lastPathComponent, isDirectory: true)
    }

    private var modsDirectory: URL {
        profileURL.appendingPathComponent("mods", isDirectory: true)
    }

    @discardableResult
    private func writeJar(_ name: String, contents: String) throws -> URL {
        let url = modsDirectory.appendingPathComponent(name)
        try contents.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func rebuild() async throws {
        _ = try await DIContainer.shared.core.directoryHashCache.hashes(in: modsDirectory, mode: .full)
    }

    func testAddingAndDeletingFilesPostNotification() async throws {
        try writeJar("a.jar", contents: "alpha")

        let added = expectation(forNotification: .localResourceChanged, object: nil)
        try await rebuild()
        await fulfillment(of: [added], timeout: 2)

        try writeJar("b.jar", contents: "beta")

        let addedSecond = expectation(forNotification: .localResourceChanged, object: nil)
        try await rebuild()
        await fulfillment(of: [addedSecond], timeout: 2)

        try FileManager.default.removeItem(at: modsDirectory.appendingPathComponent("b.jar"))

        let removed = expectation(forNotification: .localResourceChanged, object: nil)
        try await rebuild()
        await fulfillment(of: [removed], timeout: 2)
    }

    func testWatcherRemovesLastFileBeforeFirstHashLookup() async throws {
        let file = try writeJar("a.jar", contents: "alpha")
        let core = DIContainer.shared.core
        let files = try await ModScanner.archiveFiles(in: modsDirectory) ?? []
        XCTAssertEqual(files.map(\.lastPathComponent), [file.lastPathComponent])
        let gameName = profileURL.lastPathComponent
        let removed = expectation(forNotification: .localResourceChanged, object: nil) {
            $0.matchesResource(gameName: gameName, query: "mod")
        }

        try FileManager.default.removeItem(at: file)
        await fulfillment(of: [removed], timeout: 10)
        let hashes = await core.modScanner.installedHashes(in: modsDirectory)
        XCTAssertEqual(hashes, [])
        let remaining = try await ModScanner.archiveFiles(in: modsDirectory) ?? []
        XCTAssertTrue(remaining.isEmpty)
    }

    func testWatcherCollectsAllWritesAndForgetsRemovedDirectory() async throws {
        _ = try await DIContainer.shared.core.directoryHashCache.hashes(in: modsDirectory)
        let gameName = profileURL.lastPathComponent
        let directory = modsDirectory
        let contents = (0 ..< 20).map { "mod-\($0)" }
        let expected = Set(contents.map { SHA1Calculator.sha1(of: Data($0.utf8)) })
        let added = expectation(description: "All written archives are indexed")
        // FSEvents can deliver several batches while the files are still being written.
        let changes = NotificationCenter.default.notifications(named: .localResourceChanged)
        let observer = Task {
            for await change in changes where change.matchesResource(gameName: gameName, query: "mod") {
                if try await DIContainer.shared.core.directoryHashCache.hashes(in: directory) == expected {
                    added.fulfill()
                    return
                }
            }
        }
        defer { observer.cancel() }

        for (index, content) in contents.enumerated() {
            try writeJar("\(index).jar", contents: content)
        }
        await fulfillment(of: [added], timeout: 10)
        let hashes = try await DIContainer.shared.core.directoryHashCache.hashes(in: modsDirectory)
        XCTAssertEqual(hashes, expected)

        let removed = expectation(forNotification: .localResourceChanged, object: nil) {
            $0.matchesResource(gameName: gameName, query: "mod")
        }
        try FileManager.default.moveItem(at: modsDirectory, to: testDirectory.appendingPathComponent("removed"))
        await fulfillment(of: [removed], timeout: 10)
        try FileManager.default.createDirectory(at: modsDirectory, withIntermediateDirectories: true)
        let afterRemoval = try await DIContainer.shared.core.directoryHashCache.hashes(in: modsDirectory)
        XCTAssertTrue(afterRemoval.isEmpty)
    }

    func testDependencyLookupSeesCompletedBatchBeforeEventDelivery() async throws {
        let scanner = DIContainer.shared.core.modScanner
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: modsDirectory.path)
        _ = await scanner.installedHashes(in: modsDirectory)
        let file = try writeJar("dependency.jar", contents: "version-1")
        let hash = try SHA1Calculator.sha1(ofFileAt: file)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: modsDirectory.path)
        let installed = await scanner.installedHashes(in: modsDirectory, mode: .full)
        XCTAssertTrue(installed.contains(hash))
        let cached = await scanner.installedHashes(in: modsDirectory)
        XCTAssertEqual(cached, [hash])
    }

    func testWatcherReplacesHashForInPlaceEditWithRestoredTimestamp() async throws {
        let file = try writeJar("a.jar", contents: "version-1")
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: file.path)
        _ = try await DIContainer.shared.core.directoryHashCache.hashes(in: modsDirectory)
        let gameName = profileURL.lastPathComponent
        let updated = expectation(forNotification: .localResourceChanged, object: nil) {
            $0.matchesResource(gameName: gameName, query: "mod") && !$0.matchesResource(gameName: gameName, query: "shader")
        }
        let handle = try FileHandle(forWritingTo: file)
        try handle.write(contentsOf: Data("version-2".utf8))
        try handle.close()
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: file.path)
        await fulfillment(of: [updated], timeout: 10)
        let hashes = try await DIContainer.shared.core.directoryHashCache.hashes(in: modsDirectory)
        XCTAssertEqual(hashes, [try SHA1Calculator.sha1(ofFileAt: file)])
    }

    func testRenamingToDisabledSuffixDoesNotRefreshInstalledHashes() async throws {
        try writeJar("a.jar", contents: "alpha")

        let initial = expectation(forNotification: .localResourceChanged, object: nil)
        try await rebuild()
        await fulfillment(of: [initial], timeout: 2)

        let gameName = profileURL.lastPathComponent
        let notExpected = expectation(forNotification: .localResourceChanged, object: nil) {
            $0.matchesResource(gameName: gameName, query: "mod")
        }
        notExpected.isInverted = true

        try FileManager.default.moveItem(
            at: modsDirectory.appendingPathComponent("a.jar"),
            to: modsDirectory.appendingPathComponent("a.jar.disable"),
        )
        try await rebuild()
        await fulfillment(of: [notExpected], timeout: 1)
    }

    func testRenamingBackToEnabledDoesNotRefreshInstalledHashes() async throws {
        try writeJar("a.jar", contents: "alpha")
        try FileManager.default.moveItem(
            at: modsDirectory.appendingPathComponent("a.jar"),
            to: modsDirectory.appendingPathComponent("a.jar.disable"),
        )

        let initial = expectation(forNotification: .localResourceChanged, object: nil)
        try await rebuild()
        await fulfillment(of: [initial], timeout: 2)

        let gameName = profileURL.lastPathComponent
        let notExpected = expectation(forNotification: .localResourceChanged, object: nil) {
            $0.matchesResource(gameName: gameName, query: "mod")
        }
        notExpected.isInverted = true

        try FileManager.default.moveItem(
            at: modsDirectory.appendingPathComponent("a.jar.disable"),
            to: modsDirectory.appendingPathComponent("a.jar"),
        )
        try await rebuild()
        await fulfillment(of: [notExpected], timeout: 1)
    }

    func testProfileEventsIgnoreRootFilesAndDeduplicateResourceDirectories() {
        let rootKey = ModScanner.directoryKey(for: profilesDirectory)
        let root = URL(fileURLWithPath: rootKey, isDirectory: true)
        let canonicalMods = root.appendingPathComponent(profileURL.lastPathComponent).appendingPathComponent("mods")
        let handler = ResourceEventHandler(watchedPath: rootKey)
        var changes = ResourceEventHandler.Changes()
        handler.collectChange(
            for: root.appendingPathComponent("notes.txt").path,
            flags: FSEventStreamEventFlags(kFSEventStreamEventFlagItemIsFile),
            into: &changes,
        )
        handler.collectChange(
            for: ModScanner.directoryKey(for: modsDirectory.appendingPathComponent("nested/d.jar")),
            flags: 0,
            into: &changes,
        )
        handler.collectChange(
            for: ModScanner.directoryKey(for: modsDirectory.appendingPathComponent("notes.txt")),
            flags: 0,
            into: &changes,
        )
        handler.collectChange(for: ModScanner.directoryKey(for: profileURL) + "-other/saves/a.zip", flags: 0, into: &changes)
        XCTAssertTrue(changes.isEmpty)

        handler.collectChange(for: ModScanner.directoryKey(for: modsDirectory.appendingPathComponent("a.jar")), flags: 0, into: &changes)
        handler.collectChange(for: ModScanner.directoryKey(for: modsDirectory.appendingPathComponent("b.jar")), flags: 0, into: &changes)
        handler.collectChange(for: ModScanner.directoryKey(for: modsDirectory), flags: 0, into: &changes)
        XCTAssertEqual(changes, [canonicalMods])

        changes.removeAll()
        handler.collectChange(
            for: ModScanner.directoryKey(for: profilesDirectory.appendingPathComponent("Other/mods/c.jar")),
            flags: 0,
            into: &changes,
        )
        XCTAssertEqual(
            changes,
            [root.appendingPathComponent("Other/mods", isDirectory: true)],
        )
    }

    func testWatcherOnlyNotifiesSelectedProfile() async throws {
        let core = DIContainer.shared.core
        try writeJar("a.jar", contents: "alpha")
        _ = try await core.directoryHashCache.hashes(in: modsDirectory)

        let firstGameName = profileURL.lastPathComponent
        let secondGameName = firstGameName + "-Second"
        let secondMods = profilesDirectory.appendingPathComponent(secondGameName).appendingPathComponent("mods")
        try FileManager.default.createDirectory(at: secondMods, withIntermediateDirectories: true)
        _ = await core.modScanner.installedHashes(in: secondMods)

        let firstAdded = expectation(forNotification: .localResourceChanged, object: nil) {
            $0.matchesResource(gameName: firstGameName, query: "mod")
        }
        let secondAdded = expectation(forNotification: .localResourceChanged, object: nil) {
            $0.matchesResource(gameName: secondGameName, query: "mod")
        }
        secondAdded.isInverted = true
        try writeJar("b.jar", contents: "beta")
        try Data([1]).write(to: secondMods.appendingPathComponent("c.jar"))
        await fulfillment(of: [firstAdded, secondAdded], timeout: 2)

        let refreshed = try await core.directoryHashCache.hashes(in: modsDirectory)
        XCTAssertEqual(refreshed, [SHA1Calculator.sha1(of: Data("alpha".utf8)), SHA1Calculator.sha1(of: Data("beta".utf8))])
        let installed = await core.modScanner.installedHashes(in: secondMods)
        XCTAssertEqual(installed, [SHA1Calculator.sha1(of: Data([1]))])
    }

    func testWatcherWatchesShaderpacksCreatedAfterStart() async throws {
        let gameName = profileURL.lastPathComponent
        let shaderpacks = profileURL.appendingPathComponent("shaderpacks", isDirectory: true)
        let added = expectation(forNotification: .localResourceChanged, object: nil) {
            $0.matchesResource(gameName: gameName, query: "shader")
        }
        let shader = shaderpacks.appendingPathComponent("shader.zip")
        try FileManager.default.createDirectory(at: shaderpacks, withIntermediateDirectories: true)
        try Data([1]).write(to: shader)
        await fulfillment(of: [added], timeout: 10)
        let installed = try await DIContainer.shared.core.directoryHashCache.hashes(in: shaderpacks)
        XCTAssertEqual(installed, [SHA1Calculator.sha1(of: Data([1]))])

        let removed = expectation(forNotification: .localResourceChanged, object: nil) {
            $0.matchesResource(gameName: gameName, query: "shader")
        }
        try FileManager.default.removeItem(at: shader)
        await fulfillment(of: [removed], timeout: 10)
        let hashes = try await DIContainer.shared.core.directoryHashCache.hashes(in: shaderpacks)
        XCTAssertEqual(hashes, [])
    }

    func testWatcherCoversWorkspaceButOnlyNotifiesSelectedProfile() async throws {
        let oldGameName = profileURL.lastPathComponent
        let newGameName = oldGameName + "-Other"
        let newProfile = profilesDirectory.appendingPathComponent(newGameName, isDirectory: true)
        let newMods = newProfile.appendingPathComponent("mods", isDirectory: true)
        let saves = newProfile.appendingPathComponent("saves", isDirectory: true)
        try FileManager.default.createDirectory(at: newMods, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: saves, withIntermediateDirectories: true)

        await repository?.setNotificationProfile(newProfile)

        let added = expectation(forNotification: .localResourceChanged, object: nil) {
            $0.matchesResource(gameName: newGameName, query: "mod")
        }
        try Data([1]).write(to: newMods.appendingPathComponent("a.jar"))
        await fulfillment(of: [added], timeout: 10)

        let ignored = expectation(forNotification: .localResourceChanged, object: nil) {
            $0.matchesResource(gameName: oldGameName, query: "mod")
                || $0.matchesResource(gameName: newGameName, query: "mod")
        }
        ignored.isInverted = true
        try writeJar("old.jar", contents: "old")
        try Data([1]).write(to: saves.appendingPathComponent("unrelated.zip"))
        await fulfillment(of: [ignored], timeout: 2)
    }

    func testLeavingGameStopsNotificationsButKeepsSnapshot() async throws {
        let cache = DIContainer.shared.core.directoryHashCache
        _ = try await cache.hashes(in: modsDirectory)
        await repository?.setNotificationProfile(nil)

        let gameName = profileURL.lastPathComponent
        let ignored = expectation(forNotification: .localResourceChanged, object: nil) {
            $0.matchesResource(gameName: gameName, query: "mod")
        }
        ignored.isInverted = true
        let file = try writeJar("new.jar", contents: "new")
        await cache.directoryDidChange(modsDirectory)
        let installed = try await cache.hashes(in: modsDirectory)
        XCTAssertEqual(installed, [try SHA1Calculator.sha1(ofFileAt: file)])
        await fulfillment(of: [ignored], timeout: 1)
    }

    func testWatcherDoesNotRefreshWhenFileCountChangesButHashesMatch() async throws {
        let gameName = profileURL.lastPathComponent
        let file = try writeJar("a.jar", contents: "alpha")
        _ = try await DIContainer.shared.core.directoryHashCache.hashes(in: modsDirectory)
        let refreshed = expectation(forNotification: .localResourceChanged, object: nil) {
            $0.matchesResource(gameName: gameName, query: "mod")
        }
        refreshed.isInverted = true
        try FileManager.default.copyItem(at: file, to: modsDirectory.appendingPathComponent("copy.jar"))
        await fulfillment(of: [refreshed], timeout: 2)
    }
}
