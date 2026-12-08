//
//  ModUpdateCheckerTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import XCTest

final class ModUpdateCheckerTests: XCTestCase {
    func testUpdateCheckResult_hasUpdate() {
        let result = ModUpdateChecker.UpdateCheckResult(hasUpdate: true)

        XCTAssertTrue(result.hasUpdate)
    }

    func testUpdateCheckResult_noUpdate() {
        let result = ModUpdateChecker.UpdateCheckResult(hasUpdate: false)

        XCTAssertFalse(result.hasUpdate)
    }
}
