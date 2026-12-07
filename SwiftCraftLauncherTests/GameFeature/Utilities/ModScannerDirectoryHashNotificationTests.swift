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
    private var temporaryProfile: URL?

    override func setUpWithError() throws {
        let profile = FileManager.default.temporaryDirectory
            .resolvingSymlinksInPath()
            .appendingPathComponent("HashNotificationTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(
            at: profile.appendingPathComponent("mods", isDirectory: true),
            withIntermediateDirectories: true,
        )
        temporaryProfile = profile
    }

    override func tearDownWithError() throws {
        if let temporaryProfile {
            try? FileManager.default.removeItem(at: temporaryProfile)
        }
        temporaryProfile = nil
    }

    private var profileURL: URL {
        guard let temporaryProfile else {
            preconditionFailure("setUpWithError must run before the test body")
        }
        return temporaryProfile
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
        try await DIContainer.shared.core.modScanner.rebuildDirectoryHashes(
            dir: modsDirectory,
            gameNameHint: "HashNotificationTests",
            notify: notify,
        )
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
    func testWatcherDeliversNotificationWhenFileIsAdded() async throws {
        try writeJar("a.jar", contents: "alpha")
        try await rebuild(notify: false)

        let registry = DIContainer.shared.core.modDirectoryWatcherRegistry
        await registry.setActiveGameDirectory(profileURL)
        await registry.ensureWatching(directoryURL: modsDirectory, gameNameHint: "HashNotificationTests")

        let added = expectation(forNotification: .localResourceChanged, object: nil)
        try writeJar("b.jar", contents: "beta")
        await fulfillment(of: [added], timeout: 10)
    }

    /// A rename inside a watched directory must not reach the observer.
    func testWatcherDeliversNoNotificationOnRename() async throws {
        try writeJar("a.jar", contents: "alpha")
        try await rebuild(notify: false)

        let registry = DIContainer.shared.core.modDirectoryWatcherRegistry
        await registry.setActiveGameDirectory(profileURL)
        await registry.ensureWatching(directoryURL: modsDirectory, gameNameHint: "HashNotificationTests")

        let notExpected = expectation(forNotification: .localResourceChanged, object: nil)
        notExpected.isInverted = true

        try FileManager.default.moveItem(
            at: modsDirectory.appendingPathComponent("a.jar"),
            to: modsDirectory.appendingPathComponent("a.jar.disable"),
        )
        await fulfillment(of: [notExpected], timeout: 3)
    }
}
