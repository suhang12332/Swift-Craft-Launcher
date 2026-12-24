//
//  ModUpdateCheckerTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import XCTest

final class ModUpdateCheckerTests: XCTestCase {
    func testUpdateCheckResult_cases() {
        let updateAvailable = ModUpdateChecker.UpdateCheckResult.updateAvailable
        let upToDate = ModUpdateChecker.UpdateCheckResult.upToDate
        let failed = ModUpdateChecker.UpdateCheckResult.failed

        guard case .updateAvailable = updateAvailable else {
            return XCTFail("Expected updateAvailable")
        }
        guard case .upToDate = upToDate else {
            return XCTFail("Expected upToDate")
        }
        guard case .failed = failed else {
            return XCTFail("Expected failed")
        }
    }
}
