//
//  LazyViewModelTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import XCTest

@MainActor
final class LazyViewModelTests: XCTestCase {
    private final class Model { }

    func testValueCreatesTheModelOnce() {
        var creationCount = 0
        let lazyViewModel = LazyViewModel<Model> {
            creationCount += 1
            return Model()
        }

        let first = lazyViewModel.value
        let second = lazyViewModel.value

        XCTAssertIdentical(first, second)
        XCTAssertEqual(creationCount, 1)
    }
}
