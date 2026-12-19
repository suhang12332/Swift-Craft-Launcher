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
            requiredMajorVersion: 17,
            globalPath: "/local/bin/java",
            instancePath: "",
            majorVersion: { $0 == "/local/bin/java" ? 17 : nil },
            resolveManaged: resolveManaged,
        )

        XCTAssertEqual(path, "/local/bin/java")
        XCTAssertTrue(managedCalls.isEmpty)
    }

    func testStaleLocalJavaThrowsWithoutManagedFallback() async throws {
        do {
            _ = try await GameInstaller.resolveJavaPath(
                component: "java-runtime-gamma",
                requiredMajorVersion: 17,
                globalPath: "/missing/bin/java",
                instancePath: "",
                majorVersion: { _ in nil },
                resolveManaged: resolveManaged,
            )
            XCTFail("Expected an unavailable Java error")
        } catch let error as GlobalError {
            XCTAssertEqual(error.i18nKey, "error.validation.java_unavailable")
        }
        XCTAssertTrue(managedCalls.isEmpty)
    }

    func testLocalJavaOlderThanManifestThrows() async throws {
        do {
            _ = try await GameInstaller.resolveJavaPath(
                component: "java-runtime-delta",
                requiredMajorVersion: 21,
                globalPath: "/local/bin/java",
                instancePath: "",
                majorVersion: { _ in 17 },
                resolveManaged: resolveManaged,
            )
            XCTFail("Expected an incompatible Java error")
        } catch let error as GlobalError {
            XCTAssertEqual(error.i18nKey, "error.validation.java_version_incompatible")
        }
        XCTAssertTrue(managedCalls.isEmpty)
    }

    func testParsesJavaMajorVersionOutput() {
        XCTAssertEqual(JavaManager.parseMajorVersion(fromVersionOutput: "openjdk version \"21.0.2\" 2024-01-16"), 21)
        XCTAssertEqual(JavaManager.parseMajorVersion(fromVersionOutput: "java version \"1.8.0_392\""), 8)
        XCTAssertEqual(JavaManager.parseMajorVersion(fromVersionOutput: "Picked up JAVA_TOOL_OPTIONS: -Xss4m\nopenjdk version \"25-ea\""), 25)
        XCTAssertNil(JavaManager.parseMajorVersion(fromVersionOutput: "garbage"))
    }

    func testManualLoaderUpdatePrefersInstanceJava() async throws {
        let path = try await GameInstaller.resolveJavaPath(
            component: "java-runtime-gamma",
            requiredMajorVersion: 17,
            globalPath: "/local/bin/java",
            instancePath: "/instance/bin/java",
            majorVersion: { $0 == "/instance/bin/java" ? 21 : nil },
            resolveManaged: resolveManaged,
        )

        XCTAssertEqual(path, "/instance/bin/java")
        XCTAssertTrue(managedCalls.isEmpty)
    }

    func testAutomaticResolvesManifestComponentOnce() async throws {
        let path = try await GameInstaller.resolveJavaPath(
            component: "java-runtime-delta",
            requiredMajorVersion: 21,
            globalPath: "",
            instancePath: "/instance/bin/java",
            majorVersion: { _ in
                XCTFail("Automatic selection should use the managed resolver")
                return nil
            },
            resolveManaged: resolveManaged,
        )

        XCTAssertEqual(path, "/managed/bin/java")
        XCTAssertEqual(managedCalls, ["java-runtime-delta"])
    }
}
