//
//  JavaSelectionTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import XCTest

@MainActor
final class JavaSelectionTests: XCTestCase {
    private var managedCalls: [String] = []

    private func resolveManaged(_ component: String) async -> String {
        managedCalls.append(component)
        return "/managed/bin/java"
    }

    func testLocalJavaSkipsManagedResolution() async throws {
        let path = try await GameInstaller.resolveJavaPath(
            component: "java-runtime-gamma",
            globalPath: "/local/bin/java",
            instancePath: "",
            canRun: { $0 == "/local/bin/java" },
            resolveManaged: resolveManaged,
        )

        XCTAssertEqual(path, "/local/bin/java")
        XCTAssertTrue(managedCalls.isEmpty)
    }

    func testStaleLocalJavaThrowsWithoutManagedFallback() async throws {
        do {
            _ = try await GameInstaller.resolveJavaPath(
                component: "java-runtime-gamma",
                globalPath: "/missing/bin/java",
                instancePath: "",
                canRun: { _ in false },
                resolveManaged: resolveManaged,
            )
            XCTFail("Expected an unavailable Java error")
        } catch let error as GlobalError {
            XCTAssertEqual(error.i18nKey, "error.validation.java_unavailable")
        }
        XCTAssertTrue(managedCalls.isEmpty)
    }

    func testManualLoaderUpdatePrefersInstanceJava() async throws {
        let path = try await GameInstaller.resolveJavaPath(
            component: "java-runtime-gamma",
            globalPath: "/local/bin/java",
            instancePath: "/instance/bin/java",
            canRun: { $0 == "/instance/bin/java" },
            resolveManaged: resolveManaged,
        )

        XCTAssertEqual(path, "/instance/bin/java")
        XCTAssertTrue(managedCalls.isEmpty)
    }

    func testAutomaticResolvesManifestComponentOnce() async throws {
        let path = try await GameInstaller.resolveJavaPath(
            component: "java-runtime-delta",
            globalPath: "",
            instancePath: "/instance/bin/java",
            canRun: { _ in
                XCTFail("Automatic selection should use the managed resolver")
                return false
            },
            resolveManaged: resolveManaged,
        )

        XCTAssertEqual(path, "/managed/bin/java")
        XCTAssertEqual(managedCalls, ["java-runtime-delta"])
    }
}
