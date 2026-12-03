//
//  JvmArgumentsBuilderTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import XCTest

final class JvmArgumentsBuilderTests: XCTestCase {
    func testBuild_withoutSavedSettings_returnsEmpty() {
        let game = makeGame(garbageCollector: nil, optimizationPreset: nil)

        XCTAssertTrue(JvmArgumentsBuilder.build(for: game).isEmpty)
    }

    func testBuild_includesCustomArgumentsWithoutSavedSettings() {
        let game = makeGame(
            garbageCollector: nil,
            optimizationPreset: nil,
            customJvmArguments: "-Dfoo=bar\n-Dbaz=qux",
        )

        XCTAssertEqual(JvmArgumentsBuilder.build(for: game), ["-Dfoo=bar", "-Dbaz=qux"])
    }

    func testBuild_deduplicatesGeneratedAndCustomArguments() {
        let game = makeGame(
            garbageCollector: "serial",
            optimizationPreset: "basic",
            customJvmArguments: "-XX:+UseSerialGC -Dfoo=bar -Dfoo=bar",
        )

        XCTAssertEqual(JvmArgumentsBuilder.build(for: game), [
            "-XX:+UseSerialGC",
            "-Dfoo=bar",
        ])
    }

    func testBuild_g1Maximum_includesAikarAndNetworkFlags() {
        let game = makeGame(
            garbageCollector: "g1gc",
            optimizationPreset: "maximum",
            javaVersion: 21,
        )

        let arguments = JvmArgumentsBuilder.build(for: game)

        XCTAssertTrue(arguments.contains("-XX:+UseG1GC"))
        XCTAssertTrue(arguments.contains("-XX:+ParallelRefProcEnabled"))
        XCTAssertTrue(arguments.contains("-XX:MaxGCPauseMillis=200"))
        XCTAssertTrue(arguments.contains("-XX:+AlwaysPreTouch"))
        XCTAssertTrue(arguments.contains("-XX:+OptimizeStringConcat"))
        XCTAssertTrue(arguments.contains("-XX:+OmitStackTraceInFastThrow"))
        XCTAssertTrue(arguments.contains("-XX:+UseCompressedOops"))
        XCTAssertTrue(arguments.contains("-XX:+UseCompressedClassPointers"))
        XCTAssertTrue(arguments.contains("-Djava.net.preferIPv4Stack=true"))
        XCTAssertFalse(arguments.contains("-XX:+UseCompactObjectHeaders"))
    }

    func testBuild_nonG1Maximum_fallsBackToBalanced() {
        let game = makeGame(
            garbageCollector: "zgc",
            optimizationPreset: "maximum",
            javaVersion: 21,
        )

        let arguments = JvmArgumentsBuilder.build(for: game)

        XCTAssertTrue(arguments.contains("-XX:+UseZGC"))
        XCTAssertTrue(arguments.contains("-XX:+OptimizeStringConcat"))
        XCTAssertFalse(arguments.contains("-XX:+AlwaysPreTouch"))
        XCTAssertFalse(arguments.contains("-Djava.net.preferIPv4Stack=true"))
    }

    func testBuild_memoryFlagsByJavaVersion() {
        let java8 = JvmArgumentsBuilder.build(
            garbageCollector: .serial,
            preset: .balanced,
            javaVersion: 8,
        )
        XCTAssertTrue(java8.contains("-XX:+UseCompressedOops"))
        XCTAssertFalse(java8.contains("-XX:+UseCompressedClassPointers"))
        XCTAssertFalse(java8.contains("-XX:+UseCompactObjectHeaders"))

        let java17 = JvmArgumentsBuilder.build(
            garbageCollector: .serial,
            preset: .balanced,
            javaVersion: 17,
        )
        XCTAssertTrue(java17.contains("-XX:+UseCompressedClassPointers"))
        XCTAssertFalse(java17.contains("-XX:+UseCompactObjectHeaders"))

        let java25 = JvmArgumentsBuilder.build(
            garbageCollector: .serial,
            preset: .balanced,
            javaVersion: 25,
        )
        XCTAssertTrue(java25.contains("-XX:+UseCompressedClassPointers"))
        XCTAssertTrue(java25.contains("-XX:+UseCompactObjectHeaders"))
    }

    func testBuild_unsupportedGarbageCollector_fallsBackToSupportedOne() {
        let game = makeGame(
            garbageCollector: "zgc",
            optimizationPreset: "balanced",
            javaVersion: 8,
        )

        let arguments = JvmArgumentsBuilder.build(for: game)

        XCTAssertTrue(arguments.contains("-XX:+UseG1GC"))
        XCTAssertFalse(arguments.contains("-XX:+UseZGC"))
    }

    func testBuild_basic_hasNoOptimizationFlags() {
        let arguments = JvmArgumentsBuilder.build(
            garbageCollector: .serial,
            preset: .basic,
            javaVersion: 21,
        )

        XCTAssertEqual(arguments, ["-XX:+UseSerialGC"])
    }

    private func makeGame(
        garbageCollector: String?,
        optimizationPreset: String?,
        customJvmArguments: String? = nil,
        javaVersion: Int = 21,
    ) -> GameVersionInfo {
        GameVersionInfo(
            gameName: "TestGame",
            gameIcon: "",
            gameVersion: "1.20.1",
            assetIndex: "17",
            modLoader: "vanilla",
            customJvmArguments: customJvmArguments,
            garbageCollector: garbageCollector,
            optimizationPreset: optimizationPreset,
            javaVersion: javaVersion,
        )
    }
}
