//
//  ModPackInstallStateTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import XCTest

@MainActor
final class ModPackInstallStateTests: XCTestCase {
    func testDefaultValues() {
        let state = ModPackInstallState()

        XCTAssertFalse(state.isInstalling)
        for phase in ModPackInstallPhase.allCases {
            let progress = state.phase(phase)
            XCTAssertEqual(progress.progress, 0)
            XCTAssertEqual(progress.completed, 0)
            XCTAssertEqual(progress.total, 0)
            XCTAssertEqual(progress.currentFile, "")
        }
    }

    func testStartInstallation_createsAllPhasesAtZero() {
        let state = ModPackInstallState()

        state.startInstallation(overridesTotal: 3, filesTotal: 10, dependenciesTotal: 5)

        XCTAssertTrue(state.isInstalling)
        XCTAssertEqual(state.phase(.overrides).total, 3)
        XCTAssertEqual(state.phase(.files).total, 10)
        XCTAssertEqual(state.phase(.dependencies).total, 5)
        for phase in ModPackInstallPhase.allCases {
            XCTAssertEqual(state.phase(phase).completed, 0)
            XCTAssertEqual(state.phase(phase).progress, 0)
        }
    }

    func testStartInstallation_resetsPreviousProgress() {
        let state = ModPackInstallState()
        state.startInstallation(overridesTotal: 3, filesTotal: 10, dependenciesTotal: 5)
        state.update(.files, fileName: "old.jar", completed: 9, total: 10)

        state.startInstallation(overridesTotal: 1, filesTotal: 2, dependenciesTotal: 0)

        XCTAssertEqual(state.phase(.files).total, 2)
        XCTAssertEqual(state.phase(.files).completed, 0)
        XCTAssertEqual(state.phase(.files).progress, 0)
        XCTAssertEqual(state.phase(.overrides).total, 1)
        XCTAssertEqual(state.phase(.dependencies).total, 0)
    }

    func testUpdateProgressPerPhase() {
        let state = ModPackInstallState()

        state.update(.overrides, fileName: "options.txt", completed: 1, total: 4)
        state.update(.files, fileName: "mod.jar", completed: 5, total: 10)
        state.update(.dependencies, fileName: "dep.jar", completed: 3, total: 5)

        XCTAssertEqual(state.phase(.overrides).progress, 0.25, accuracy: 0.001)
        XCTAssertEqual(state.phase(.files).progress, 0.5, accuracy: 0.001)
        XCTAssertEqual(state.phase(.dependencies).progress, 0.6, accuracy: 0.001)
        XCTAssertEqual(state.phase(.files).currentFile, "mod.jar")
    }

    func testUpdateProgress_zeroTotal() {
        let state = ModPackInstallState()

        state.update(.files, fileName: "mod.jar", completed: 5, total: 0)

        XCTAssertEqual(state.phase(.files).progress, 0)
    }

    func testUpdateProgress_completedExceedsTotal() {
        let state = ModPackInstallState()

        state.update(.files, fileName: "mod.jar", completed: 20, total: 10)

        XCTAssertEqual(state.phase(.files).progress, 1.0)
    }

    func testUpdateProgress_doesNotGoBackwards() {
        let state = ModPackInstallState()

        state.update(.files, fileName: "six.jar", completed: 6, total: 10)
        state.update(.files, fileName: "five.jar", completed: 5, total: 10)

        XCTAssertEqual(state.phase(.files).completed, 6)
        XCTAssertEqual(state.phase(.files).progress, 0.6, accuracy: 0.001)
        XCTAssertEqual(state.phase(.files).currentFile, "six.jar")
    }

    func testUpdateProgress_negativeCompleted() {
        let state = ModPackInstallState()

        state.update(.dependencies, fileName: "dep.jar", completed: -1, total: 10)

        XCTAssertEqual(state.phase(.dependencies).progress, 0)
    }

    func testMarkHandledResource_incrementsFilesProgress() {
        let state = ModPackInstallState()
        state.startInstallation(overridesTotal: 0, filesTotal: 10, dependenciesTotal: 5)

        state.markHandledResource(name: "failed-mod.jar")
        state.markHandledResource(name: "another.jar")

        XCTAssertEqual(state.phase(.files).completed, 2)
        XCTAssertEqual(state.phase(.files).currentFile, "another.jar")
        XCTAssertEqual(state.phase(.files).progress, 0.2, accuracy: 0.001)
        XCTAssertEqual(state.phase(.dependencies).completed, 0)
    }

    func testMarkHandledResource_clampsAtTotal() {
        let state = ModPackInstallState()
        state.startInstallation(overridesTotal: 0, filesTotal: 2, dependenciesTotal: 2)

        state.markHandledResource(name: "a")
        state.markHandledResource(name: "b")
        state.markHandledResource(name: "c")

        XCTAssertEqual(state.phase(.files).completed, 2)
        XCTAssertEqual(state.phase(.files).progress, 1.0)
    }

    func testReset_clearsEverything() {
        let state = ModPackInstallState()
        state.startInstallation(overridesTotal: 3, filesTotal: 10, dependenciesTotal: 5)
        state.update(.overrides, fileName: "o", completed: 1, total: 3)
        state.update(.files, fileName: "f", completed: 5, total: 10)
        state.update(.dependencies, fileName: "d", completed: 2, total: 5)

        state.reset()

        XCTAssertFalse(state.isInstalling)
        for phase in ModPackInstallPhase.allCases {
            let progress = state.phase(phase)
            XCTAssertEqual(progress.progress, 0)
            XCTAssertEqual(progress.completed, 0)
            XCTAssertEqual(progress.total, 0)
            XCTAssertEqual(progress.currentFile, "")
        }
    }

    func testWaitUntilProgressViewVisible_resumesWhenMarkedFirst() async {
        let state = ModPackInstallState()
        state.startInstallation(overridesTotal: 1, filesTotal: 1, dependenciesTotal: 0)

        state.markProgressViewVisible()
        await state.waitUntilProgressViewVisible(timeout: .seconds(1))
    }

    func testWaitUntilProgressViewVisible_resumesAfterMark() async {
        let state = ModPackInstallState()
        state.startInstallation(overridesTotal: 1, filesTotal: 1, dependenciesTotal: 0)

        let waiter = Task { await state.waitUntilProgressViewVisible(timeout: .seconds(1)) }
        await Task.yield()
        state.markProgressViewVisible()
        await waiter.value
    }

    func testWaitUntilProgressViewVisible_timesOut() async {
        let state = ModPackInstallState()
        state.startInstallation(overridesTotal: 1, filesTotal: 1, dependenciesTotal: 0)

        await state.waitUntilProgressViewVisible(timeout: .milliseconds(50))
    }

    func testReset_resumesVisibilityWaiter() async {
        let state = ModPackInstallState()
        state.startInstallation(overridesTotal: 1, filesTotal: 1, dependenciesTotal: 0)

        let waiter = Task { await state.waitUntilProgressViewVisible(timeout: .seconds(1)) }
        await Task.yield()
        state.reset()
        await waiter.value
    }
}
