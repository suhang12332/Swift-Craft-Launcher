//
//  ModScannerDirectoryHashNotificationTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import XCTest

/// Verifies that `.localResourceChanged` is only posted when the directory's resource set really changed,
/// so that a pure rename (toggling a resource's `.disable` suffix) does not re-scan the UI.
final class ModScannerDirectoryHashNotificationTests: XCTestCase {
    private var temporaryDirectory: URL?

    override func setUpWithError() throws {
        let directory = FileManager.default.temporaryDirectory
            .resolvingSymlinksInPath()
            .appendingPathComponent("HashNotificationTests-\(UUID().uuidString)", isDirectory: true)
        temporaryDirectory = directory
        try FileManager.default.createDirectory(
            at: modsDirectory,
            withIntermediateDirectories: true,
        )
    }

    override func tearDownWithError() throws {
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

    private func writeJar(_ name: String, contents: String) throws -> URL {
        let url = modsDirectory.appendingPathComponent(name)
        try contents.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func rebuild(notify: Bool = true) async throws {
        _ = try await DIContainer.shared.core.modScanner.rebuildDirectoryHashes(
            dir: modsDirectory,
            gameNameHint: profileURL.lastPathComponent,
            notify: notify,
        )
    }

    private func startWorkspaceWatcher() throws -> ModsDirectoryTreeWatcher {
        try XCTUnwrap(ModsDirectoryTreeWatcher(profilesDirectory: profilesDirectory))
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

    func testIncrementalDeletionNotifiesOnceEvenAfterRebuild() async throws {
        let file = try writeJar("a.jar", contents: "alpha")
        let hash = try SHA1Calculator.sha1(ofFileAt: file)
        try await rebuild(notify: false)

        let gameName = profileURL.lastPathComponent
        let removed = expectation(forNotification: .localResourceChanged, object: nil) {
            $0.userInfo?["gameName"] as? String == gameName
        }
        removed.assertForOverFulfill = true

        try FileManager.default.removeItem(at: file)
        await DIContainer.shared.core.modScanner.removeResourceHash(hash, in: modsDirectory)
        let hashes = await DIContainer.shared.core.directoryHashCache.get(for: modsDirectory)
        XCTAssertEqual(hashes, [])
        try await rebuild()
        await fulfillment(of: [removed], timeout: 2)
    }

    func testIncrementalInstallNotifiesOnceEvenAfterRebuild() async throws {
        try await rebuild(notify: false)

        let gameName = profileURL.lastPathComponent
        let added = expectation(forNotification: .localResourceChanged, object: nil) {
            $0.userInfo?["gameName"] as? String == gameName
        }
        added.assertForOverFulfill = true

        let file = try writeJar("a.jar", contents: "alpha")
        let hash = try SHA1Calculator.sha1(ofFileAt: file)
        await DIContainer.shared.core.modScanner.addResourceHash(hash, in: modsDirectory)
        let hashes = await DIContainer.shared.core.directoryHashCache.get(for: modsDirectory)
        XCTAssertEqual(hashes, [hash])
        try await rebuild()
        await fulfillment(of: [added], timeout: 2)
    }

    func testRenamingToDisabledSuffixPostsNoNotification() async throws {
        try writeJar("a.jar", contents: "alpha")

        let initial = expectation(forNotification: .localResourceChanged, object: nil)
        try await rebuild()
        await fulfillment(of: [initial], timeout: 2)

        let notExpected = expectation(forNotification: .localResourceChanged, object: nil)
        notExpected.isInverted = true

        try FileManager.default.moveItem(
            at: modsDirectory.appendingPathComponent("a.jar"),
            to: modsDirectory.appendingPathComponent("a.jar.disable"),
        )
        try await rebuild()
        await fulfillment(of: [notExpected], timeout: 1)
    }

    func testRenamingBackToEnabledPostsNoNotification() async throws {
        try writeJar("a.jar", contents: "alpha")
        try FileManager.default.moveItem(
            at: modsDirectory.appendingPathComponent("a.jar"),
            to: modsDirectory.appendingPathComponent("a.jar.disable"),
        )

        let initial = expectation(forNotification: .localResourceChanged, object: nil)
        try await rebuild()
        await fulfillment(of: [initial], timeout: 2)

        let notExpected = expectation(forNotification: .localResourceChanged, object: nil)
        notExpected.isInverted = true

        try FileManager.default.moveItem(
            at: modsDirectory.appendingPathComponent("a.jar.disable"),
            to: modsDirectory.appendingPathComponent("a.jar"),
        )
        try await rebuild()
        await fulfillment(of: [notExpected], timeout: 1)
    }

    /// End-to-end check of the real refresh path: a file dropped into a watched directory must reach the
    /// observer through FSEvents -> hash rebuild -> `.localResourceChanged`.
    func testWorkspaceWatcherUpdatesBothProfiles() async throws {
        try writeJar("a.jar", contents: "alpha")
        try await rebuild(notify: false)

        let firstGameName = profileURL.lastPathComponent
        let secondGameName = firstGameName + "-Second"
        let secondMods = profilesDirectory.appendingPathComponent(secondGameName).appendingPathComponent("mods")
        try FileManager.default.createDirectory(at: secondMods, withIntermediateDirectories: true)
        let watcher = try startWorkspaceWatcher()
        defer { withExtendedLifetime(watcher) {} }

        let firstAdded = expectation(forNotification: .localResourceChanged, object: nil) {
            $0.userInfo?["gameName"] as? String == firstGameName
        }
        let secondAdded = expectation(forNotification: .localResourceChanged, object: nil) {
            $0.userInfo?["gameName"] as? String == secondGameName
        }
        try writeJar("b.jar", contents: "beta")
        try Data([1]).write(to: secondMods.appendingPathComponent("c.jar"))
        await fulfillment(of: [firstAdded, secondAdded], timeout: 10)
    }

    func testWorkspaceWatcherWatchesShaderpacksCreatedAfterStart() async throws {
        let gameName = profileURL.lastPathComponent
        let shaderpacks = profileURL.appendingPathComponent("shaderpacks", isDirectory: true)
        let watcher = try startWorkspaceWatcher()
        defer { withExtendedLifetime(watcher) {} }

        let added = expectation(forNotification: .localResourceChanged, object: nil) {
            $0.userInfo?["gameName"] as? String == gameName
        }
        let shader = shaderpacks.appendingPathComponent("shader.zip")
        try FileManager.default.createDirectory(at: shaderpacks, withIntermediateDirectories: true)
        try Data([1]).write(to: shader)
        await fulfillment(of: [added], timeout: 10)

        let removed = expectation(forNotification: .localResourceChanged, object: nil) {
            $0.userInfo?["gameName"] as? String == gameName
        }
        try FileManager.default.removeItem(at: shader)
        await fulfillment(of: [removed], timeout: 10)
        let hashes = await DIContainer.shared.core.directoryHashCache.get(for: shaderpacks)
        XCTAssertEqual(hashes, [])
    }

    func testWorkspaceWatcherSwitchesRootsAndIgnoresUnrelatedPaths() async throws {
        let oldGameName = profileURL.lastPathComponent
        let newGameName = oldGameName + "-Other"
        let newProfiles = testDirectory.appendingPathComponent("other-profiles", isDirectory: true)
        let newProfile = newProfiles.appendingPathComponent(newGameName, isDirectory: true)
        let newMods = newProfile.appendingPathComponent("mods", isDirectory: true)
        let saves = newProfile.appendingPathComponent("saves", isDirectory: true)
        try FileManager.default.createDirectory(at: newMods, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: saves, withIntermediateDirectories: true)

        var watcher = try startWorkspaceWatcher()
        watcher = try XCTUnwrap(ModsDirectoryTreeWatcher(profilesDirectory: newProfiles))
        defer { withExtendedLifetime(watcher) {} }

        let added = expectation(forNotification: .localResourceChanged, object: nil) {
            $0.userInfo?["gameName"] as? String == newGameName
        }
        try Data([1]).write(to: newMods.appendingPathComponent("a.jar"))
        await fulfillment(of: [added], timeout: 10)

        let ignored = expectation(forNotification: .localResourceChanged, object: nil) {
            let gameName = $0.userInfo?["gameName"] as? String
            return gameName == oldGameName || gameName == newGameName
        }
        ignored.isInverted = true
        try writeJar("old.jar", contents: "old")
        try Data([1]).write(to: saves.appendingPathComponent("unrelated.zip"))
        await fulfillment(of: [ignored], timeout: 2)
    }

    /// A rename inside a watched directory must not reach the observer.
    func testWatcherDeliversNoNotificationOnRename() async throws {
        try writeJar("a.jar", contents: "alpha")
        try await rebuild(notify: false)

        let watcher = try startWorkspaceWatcher()
        defer { withExtendedLifetime(watcher) {} }

        let notExpected = expectation(forNotification: .localResourceChanged, object: nil)
        notExpected.isInverted = true

        try FileManager.default.moveItem(
            at: modsDirectory.appendingPathComponent("a.jar"),
            to: modsDirectory.appendingPathComponent("a.jar.disable"),
        )
        await fulfillment(of: [notExpected], timeout: 3)
    }
}
