//
//  MinecraftFileManagerTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import XCTest

final class MinecraftFileManagerTests: XCTestCase {
    func testCoreDownloadPlan_excludesAssetIndex() throws {
        let manifest = try decodeManifest()
        let plan = MinecraftFileManager.CoreDownloadPlan(manifest: manifest)

        // client.jar + logging config; the asset index is not part of file progress.
        XCTAssertEqual(plan.totalFiles, 2)
    }

    func testCoreDownloadPlan_countsOnlySelectedLibrariesAndNativeArtifacts() throws {
        let manifest = try decodeManifest(libraries: """
        [
            {"name": "org.example:platform:1.0", "downloads": {}},
            {
                "name": "org.example:unmatched:1.0",
                "natives": {"osx": "missing", "windows": "natives-windows"},
                "downloads": {"classifiers": {
                    "natives-windows": {"sha1": "windows", "size": 1, "url": "https://e.com/windows.jar"}
                }}
            },
            {
                "name": "org.example:platform:1.0",
                "natives": {"osx": "natives-osx"},
                "downloads": {"classifiers": {
                    "natives-osx": {"sha1": "mac", "size": 1, "url": "https://e.com/mac.jar"}
                }}
            },
            {"name": "org.example:local:1.0", "downloads": {}, "downloadable": false},
            {"name": "org.example:windows:1.0", "downloads": {}, "rules": [{"action": "allow", "os": {"name": "windows"}}]}
        ]
        """)
        let plan = MinecraftFileManager.CoreDownloadPlan(manifest: manifest)

        XCTAssertEqual(plan.libraries.map(\.library.name), ["org.example:platform:1.0", "org.example:unmatched:1.0"])
        XCTAssertEqual(plan.libraries.compactMap { $0.native?.classifier }, ["natives-osx"])
        XCTAssertEqual(plan.libraries.compactMap { $0.native?.artifact.url?.absoluteString }, ["https://e.com/mac.jar"])
        XCTAssertEqual(plan.totalFiles, 5)
    }

    private func decodeManifest(libraries: String = "[]") throws -> MinecraftVersionManifest {
        let json = """
        {
            "arguments": {"game": [], "jvm": []},
            "assetIndex": {"id": "17", "sha1": "a", "size": 1, "totalSize": 2, "url": "https://e.com/i.json"},
            "assets": "17",
            "downloads": {"client": {"sha1": "b", "size": 3, "url": "https://e.com/c.jar"}},
            "id": "1.20.1",
            "javaVersion": {"component": "java-runtime", "majorVersion": 17},
            "libraries": \(libraries),
            "logging": {"client": {"argument": "", "file": {"id": "l", "sha1": "c", "size": 4, "url": "https://e.com/l.xml"}, "type": "t"}},
            "mainClass": "Main",
            "minimumLauncherVersion": 21,
            "releaseTime": "2023-01-01",
            "time": "2023-01-01",
            "type": "release"
        }
        """
        return try JSONDecoder().decode(MinecraftVersionManifest.self, from: Data(json.utf8))
    }
}
