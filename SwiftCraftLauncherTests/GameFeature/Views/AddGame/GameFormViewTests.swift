//
//  GameFormViewTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import UniformTypeIdentifiers
import XCTest

final class GameFormViewTests: XCTestCase {
    func testCreationMode_title() {
        XCTAssertEqual(GameFormMode.creation.title, "game.form.mode.manual".localized())
    }

    func testLocalModPackMode_title() {
        let mode = GameFormMode.modPack(.local(URL(fileURLWithPath: "/tmp/test.mrpack")))
        XCTAssertEqual(mode.title, "modpack.import.title".localized())
    }

    func testRemoteModPackMode_title() {
        let mode = GameFormMode.modPack(.remoteURL)
        XCTAssertEqual(mode.title, "global_resource.download".localized())
    }

    func testProjectModPackMode_title() {
        let mode = GameFormMode.modPack(.project(projectId: "test-pack", preloadedDetail: nil))
        XCTAssertEqual(mode.title, "modpack.download.title".localized())
    }

    func testCreationMode_confirmButtonTitle() {
        XCTAssertEqual(GameFormMode.creation.confirmButtonTitle, "common.confirm".localized())
    }

    func testLocalModPackMode_confirmButtonTitle() {
        let mode = GameFormMode.modPack(.local(URL(fileURLWithPath: "/tmp/test.mrpack")))
        XCTAssertEqual(mode.confirmButtonTitle, "modpack.import.button".localized())
    }

    func testRemoteModPackMode_confirmButtonTitle() {
        let mode = GameFormMode.modPack(.remoteURL)
        XCTAssertEqual(mode.confirmButtonTitle, "common.confirm".localized())
    }

    func testProjectModPackMode_confirmButtonTitle() {
        let mode = GameFormMode.modPack(.project(projectId: "test-pack", preloadedDetail: nil))
        XCTAssertEqual(mode.confirmButtonTitle, "global_resource.download".localized())
    }

    func testShowsImportModePicker_projectModPackModeOnlyHidesPicker() {
        XCTAssertTrue(GameFormMode.creation.showsImportModePicker)
        XCTAssertTrue(GameFormMode.modPack(.local(URL(fileURLWithPath: "/tmp/test.mrpack"))).showsImportModePicker)
        XCTAssertTrue(GameFormMode.modPack(.remoteURL).showsImportModePicker)
        XCTAssertFalse(GameFormMode.modPack(.project(projectId: "test-pack", preloadedDetail: nil)).showsImportModePicker)
    }

    func testFilePickerType_modPack_allowsMrpackAndZip() {
        let types = GameFormView.FilePickerType.modPack.allowedContentTypes

        XCTAssertTrue(types.contains(.zip))
        XCTAssertTrue(types.contains { $0.preferredFilenameExtension == "mrpack" || $0 == .data })
    }

    func testFilePickerType_gameIcon_allowsImageTypes() {
        let types = GameFormView.FilePickerType.gameIcon.allowedContentTypes

        XCTAssertEqual(types, [.png, .jpeg, .gif])
    }
}
