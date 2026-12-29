//
//  GameCreationViewModelCleanupTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import SwiftUI
import XCTest

@MainActor
final class GameCreationViewModelCleanupTests: XCTestCase {
    private func makeViewModel() -> GameCreationViewModel {
        GameCreationViewModel(configuration: .standalone)
    }

    func testClearLoadedVersionsOnClose_resetsAllVersionState() {
        let vm = makeViewModel()
        vm.availableVersions = ["1.20.1", "1.21.1"]
        vm.availableLoaderVersions = ["0.14.0", "0.15.0"]
        vm.selectedGameVersion = "1.20.1"
        vm.selectedLoaderVersion = "0.14.0"
        vm.versionTime = "2024-01-01"
        vm.didInit = true

        vm.clearLoadedVersionsOnClose()

        XCTAssertTrue(vm.availableVersions.isEmpty)
        XCTAssertTrue(vm.availableLoaderVersions.isEmpty)
        XCTAssertEqual(vm.selectedGameVersion, "")
        XCTAssertEqual(vm.selectedLoaderVersion, "")
        XCTAssertEqual(vm.versionTime, "")
        XCTAssertFalse(vm.didInit)
    }

    func testClearLoadedVersionsOnClose_fromEmptyState_succeeds() {
        let vm = makeViewModel()
        vm.clearLoadedVersionsOnClose()
        XCTAssertTrue(vm.availableVersions.isEmpty)
        XCTAssertTrue(vm.availableLoaderVersions.isEmpty)
    }

    func testClearLoadedVersionsOnClose_removesPendingIconTempFile() async throws {
        let vm = makeViewModel()
        let temporary = try TemporaryFile(purpose: .gameIconPreview, fileName: "icon.png")
        defer { temporary.remove() }
        try temporary.write(Data([0x01]))

        vm.pendingIconURL = temporary.url
        vm.pendingIconData = Data([0x01])

        vm.clearLoadedVersionsOnClose()

        XCTAssertNil(vm.pendingIconURL)
        XCTAssertNil(vm.pendingIconData)

        // Cleanup runs in a detached utility task, so wait for it to finish.
        let deadline = ContinuousClock.now + .seconds(2)
        while FileManager.default.fileExists(atPath: temporary.url.path), ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: temporary.url.path))
    }
}
