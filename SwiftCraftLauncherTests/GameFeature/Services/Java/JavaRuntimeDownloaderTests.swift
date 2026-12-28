//
//  JavaRuntimeDownloaderTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import XCTest

final class JavaRuntimeDownloaderTests: XCTestCase {
    func testZuluPrefix_returnsFolderPrefixForNestedJavaBinary() {
        XCTAssertEqual(
            JavaRuntimeDownloader.zuluPrefix(in: "zulu-21.jre/Contents/Home/bin/java"),
            "zulu-21.jre/",
        )
    }

    func testZuluPrefix_returnsPrefixWithLeadingDirectories() {
        XCTAssertEqual(
            JavaRuntimeDownloader.zuluPrefix(in: "runtime/zulu-17.jre/Contents/Home/bin/java"),
            "runtime/zulu-17.jre/",
        )
    }

    func testZuluPrefix_returnsNilForOrdinaryPath() {
        XCTAssertNil(JavaRuntimeDownloader.zuluPrefix(in: "Contents/Home/bin/java"))
    }

    func testZuluPrefix_returnsNilWhenJreComponentLacksZuluPrefix() {
        XCTAssertNil(JavaRuntimeDownloader.zuluPrefix(in: "custom.jre/Contents/Home/bin/java"))
    }

    func testZuluPrefix_returnsNilWhenZuluComponentLacksJreSuffix() {
        XCTAssertNil(JavaRuntimeDownloader.zuluPrefix(in: "zulu-21/Contents/Home/bin/java"))
    }

    func testZuluPrefix_returnsNilForEmptyPath() {
        XCTAssertNil(JavaRuntimeDownloader.zuluPrefix(in: ""))
    }
}
