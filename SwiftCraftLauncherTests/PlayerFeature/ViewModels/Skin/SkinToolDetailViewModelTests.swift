//
//  SkinToolDetailViewModelTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import AppKit
import ImageIO
@testable import SwiftCraftLauncher
import XCTest

@MainActor
final class SkinToolDetailViewModelTests: XCTestCase {
    // MARK: - Helpers

    private func makeSkinInfo(
        skinURL: String? = nil,
        model: PlayerSkinService.PublicSkinInfo.SkinModel = .classic,
        capeURL: String? = nil,
    ) -> PlayerSkinService.PublicSkinInfo {
        PlayerSkinService.PublicSkinInfo(
            skinURL: skinURL,
            model: model,
            capeURL: capeURL,
            fetchedAt: Date(timeIntervalSince1970: 1_000_000),
        )
    }

    private func makeProfile(capes: [Cape]? = nil) -> MinecraftProfileResponse {
        MinecraftProfileResponse(
            id: "uuid",
            name: "TestPlayer",
            skins: [],
            capes: capes,
            accessToken: "token",
            authXuid: "xuid",
        )
    }

    private func makeViewModel(
        skinInfo: PlayerSkinService.PublicSkinInfo? = nil,
        profile: MinecraftProfileResponse? = nil,
    ) -> SkinToolDetailViewModel {
        SkinToolDetailViewModel(preloadedSkinInfo: skinInfo, preloadedProfile: profile)
    }

    private func makeOfflinePlayer() -> Player {
        Player(
            profile: UserProfile(id: "offline-uuid", name: "Offline", avatar: "steve", isCurrent: false),
            credential: nil,
        )
    }

    private func makePNGData() -> Data {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
        guard let context = CGContext(
            data: nil,
            width: 1,
            height: 1,
            bitsPerComponent: 8,
            bytesPerRow: 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo,
        ), let cgImage = context.makeImage() else {
            XCTFail("Failed to create a 1x1 CGImage")
            return Data()
        }

        let representation = NSBitmapImageRep(cgImage: cgImage)
        guard let data = representation.representation(using: .png, properties: [:]) else {
            XCTFail("Failed to encode the CGImage as PNG")
            return Data()
        }
        return data
    }

    private func makeNSImage() -> NSImage? {
        let data = makePNGData()
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            return nil
        }
        return NSImage(cgImage: cgImage, size: NSSize(width: 1, height: 1))
    }

    private func makePendingTask() -> Task<Void, Never> {
        Task {
            _ = try? await Task.sleep(for: .seconds(10))
        }
    }

    private func waitUntil(
        timeout: TimeInterval = 2,
        condition: () -> Bool,
    ) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() {
                return true
            }
            try? await Task.sleep(for: .milliseconds(20))
        }
        return condition()
    }

    // MARK: - Initialization and derived state

    func testInit_defaults() {
        let viewModel = makeViewModel()

        XCTAssertEqual(viewModel.currentModel, .classic)
        XCTAssertFalse(viewModel.showingFileImporter)
        XCTAssertFalse(viewModel.isApplyingChanges)
        XCTAssertFalse(viewModel.isResettingSkin)
        XCTAssertFalse(viewModel.operationInProgress)
        XCTAssertNil(viewModel.selectedSkinData)
        XCTAssertNil(viewModel.selectedSkinImage)
        XCTAssertNil(viewModel.selectedSkinPath)
        XCTAssertNil(viewModel.selectedCapeId)
        XCTAssertNil(viewModel.selectedCapeImageURL)
        XCTAssertNil(viewModel.selectedCapeLocalPath)
        XCTAssertNil(viewModel.selectedCapeImage)
        XCTAssertNil(viewModel.publicSkinInfo)
        XCTAssertNil(viewModel.playerProfile)
        XCTAssertFalse(viewModel.hasChanges)
        XCTAssertNil(viewModel.currentSkinRenderImage)
        XCTAssertNil(viewModel.lastSelectedSkinData)
        XCTAssertEqual(viewModel.lastCurrentModel, .classic)
        XCTAssertNil(viewModel.lastSelectedCapeId)
        XCTAssertNil(viewModel.lastCurrentActiveCapeId)
        XCTAssertNil(viewModel.loadCapeTask)
        XCTAssertNil(viewModel.loadSkinImageTask)
        XCTAssertNil(viewModel.downloadCapeTask)
        XCTAssertNil(viewModel.resetSkinTask)
        XCTAssertNil(viewModel.applyChangesTask)
    }

    func testInit_storesPreloadedValues() {
        let skinInfo = makeSkinInfo(model: .slim)
        let profile = makeProfile()
        let viewModel = makeViewModel(skinInfo: skinInfo, profile: profile)

        XCTAssertEqual(viewModel.preloadedSkinInfo, skinInfo)
        XCTAssertEqual(viewModel.preloadedProfile, profile)
        XCTAssertNil(viewModel.publicSkinInfo)
        XCTAssertNil(viewModel.playerProfile)
    }

    func testOperationInProgress_reflectsFlags() {
        let viewModel = makeViewModel()

        viewModel.isApplyingChanges = true
        XCTAssertTrue(viewModel.operationInProgress)

        viewModel.isApplyingChanges = false
        XCTAssertFalse(viewModel.operationInProgress)

        viewModel.isResettingSkin = true
        XCTAssertTrue(viewModel.operationInProgress)

        viewModel.isApplyingChanges = true
        viewModel.isResettingSkin = false
        XCTAssertTrue(viewModel.operationInProgress)
    }

    func testCurrentActiveCapeId_readsActiveCapeFromProfile() {
        let profile = makeProfile(capes: [
            Cape(id: "cape-inactive", state: "INACTIVE", url: "https://example.com/1.png", alias: nil),
            Cape(id: "cape-active", state: "ACTIVE", url: "https://example.com/2.png", alias: nil),
        ])
        let viewModel = makeViewModel()
        viewModel.playerProfile = profile

        XCTAssertEqual(viewModel.currentActiveCapeId, "cape-active")
    }

    func testOriginalModel_readsPublicSkinInfo() {
        let viewModel = makeViewModel()
        viewModel.publicSkinInfo = makeSkinInfo(model: .slim)

        XCTAssertEqual(viewModel.originalModel, .slim)
    }

    // MARK: - Lifecycle

    func testOnAppear_withoutPreloadedData_returnsFalse() {
        let viewModel = makeViewModel()

        XCTAssertFalse(viewModel.onAppear(resolvedPlayer: nil))
        XCTAssertNil(viewModel.publicSkinInfo)
        XCTAssertNil(viewModel.playerProfile)
        XCTAssertNil(viewModel.loadCapeTask)
    }

    func testOnAppear_withPreloadedData_appliesState() {
        let skinInfo = makeSkinInfo(model: .slim)
        let profile = makeProfile()
        let viewModel = makeViewModel(skinInfo: skinInfo, profile: profile)

        XCTAssertTrue(viewModel.onAppear(resolvedPlayer: nil))
        XCTAssertEqual(viewModel.publicSkinInfo, skinInfo)
        XCTAssertEqual(viewModel.playerProfile, profile)
        XCTAssertEqual(viewModel.currentModel, .slim)
        XCTAssertNil(viewModel.selectedCapeId)
        XCTAssertFalse(viewModel.hasChanges)
        XCTAssertNotNil(viewModel.loadCapeTask)

        viewModel.onDisappear()
    }

    func testOnAppear_withActiveCape_setsSelectedCapeId() {
        let profile = makeProfile(capes: [
            Cape(id: "cape-active", state: "ACTIVE", url: "https://example.com/cape.png", alias: nil),
        ])
        let skinInfo = makeSkinInfo()
        let viewModel = makeViewModel(skinInfo: skinInfo, profile: profile)

        XCTAssertTrue(viewModel.onAppear(resolvedPlayer: nil))
        XCTAssertEqual(viewModel.selectedCapeId, "cape-active")

        // Cancel the background cape task before it reaches the network.
        viewModel.onDisappear()
    }

    func testOnDisappear_clearsState() {
        let viewModel = makeViewModel()
        viewModel.currentModel = .slim
        viewModel.showingFileImporter = true
        viewModel.isApplyingChanges = true
        viewModel.isResettingSkin = true
        viewModel.selectedSkinData = Data([1, 2, 3])
        viewModel.selectedSkinImage = NSImage(size: NSSize(width: 1, height: 1))
        viewModel.selectedSkinPath = "/tmp/skin.png"
        viewModel.selectedCapeId = "cape-1"
        viewModel.selectedCapeImageURL = "https://example.com/cape.png"
        viewModel.selectedCapeLocalPath = "/tmp/cape.png"
        viewModel.selectedCapeImage = NSImage(size: NSSize(width: 1, height: 1))
        viewModel.publicSkinInfo = makeSkinInfo()
        viewModel.playerProfile = makeProfile()
        viewModel.hasChanges = true
        viewModel.currentSkinRenderImage = NSImage(size: NSSize(width: 1, height: 1))
        viewModel.lastSelectedSkinData = Data([4, 5, 6])
        viewModel.lastCurrentModel = .slim
        viewModel.lastSelectedCapeId = "cape-1"
        viewModel.lastCurrentActiveCapeId = "cape-1"

        viewModel.onDisappear()

        XCTAssertEqual(viewModel.currentModel, .classic)
        XCTAssertFalse(viewModel.isApplyingChanges)
        XCTAssertFalse(viewModel.isResettingSkin)
        XCTAssertNil(viewModel.selectedSkinData)
        XCTAssertNil(viewModel.selectedSkinImage)
        XCTAssertNil(viewModel.selectedSkinPath)
        XCTAssertNil(viewModel.selectedCapeId)
        XCTAssertNil(viewModel.selectedCapeImageURL)
        XCTAssertNil(viewModel.selectedCapeLocalPath)
        XCTAssertNil(viewModel.selectedCapeImage)
        XCTAssertNil(viewModel.publicSkinInfo)
        XCTAssertNil(viewModel.playerProfile)
        XCTAssertFalse(viewModel.hasChanges)
        XCTAssertNil(viewModel.currentSkinRenderImage)
        XCTAssertNil(viewModel.lastSelectedSkinData)
        XCTAssertEqual(viewModel.lastCurrentModel, .classic)
        XCTAssertNil(viewModel.lastSelectedCapeId)
        XCTAssertNil(viewModel.lastCurrentActiveCapeId)
    }

    // MARK: - Change detection

    func testUpdateHasChanges_noChanges_returnsFalse() {
        let viewModel = makeViewModel()
        viewModel.updateHasChanges()

        XCTAssertFalse(viewModel.hasChanges)
        XCTAssertNil(viewModel.lastSelectedSkinData)
        XCTAssertEqual(viewModel.lastCurrentModel, .classic)
        XCTAssertNil(viewModel.lastSelectedCapeId)
        XCTAssertNil(viewModel.lastCurrentActiveCapeId)
    }

    func testUpdateHasChanges_selectedSkinData_marksChanged() {
        let viewModel = makeViewModel()
        viewModel.selectedSkinData = Data([1, 2, 3])
        viewModel.updateHasChanges()

        XCTAssertTrue(viewModel.hasChanges)
        XCTAssertEqual(viewModel.lastSelectedSkinData, Data([1, 2, 3]))

        viewModel.selectedSkinData = nil
        viewModel.updateHasChanges()
        XCTAssertFalse(viewModel.hasChanges)
    }

    func testUpdateHasChanges_modelChanged_marksChanged() {
        let viewModel = makeViewModel()
        viewModel.publicSkinInfo = makeSkinInfo(model: .classic)

        viewModel.currentModel = .slim
        viewModel.updateHasChanges()
        XCTAssertTrue(viewModel.hasChanges)

        viewModel.currentModel = .classic
        viewModel.updateHasChanges()
        XCTAssertFalse(viewModel.hasChanges)
    }

    func testUpdateHasChanges_capeSelectionChanged_marksChanged() {
        let viewModel = makeViewModel()
        viewModel.playerProfile = makeProfile(capes: [
            Cape(id: "cape-1", state: "ACTIVE", url: "https://example.com/1.png", alias: nil),
        ])

        viewModel.selectedCapeId = "cape-2"
        viewModel.updateHasChanges()
        XCTAssertTrue(viewModel.hasChanges)

        viewModel.selectedCapeId = "cape-1"
        viewModel.updateHasChanges()
        XCTAssertFalse(viewModel.hasChanges)
    }

    func testUpdateHasChanges_unchangedInputs_returnsEarly() {
        let viewModel = makeViewModel()
        viewModel.updateHasChanges()
        XCTAssertFalse(viewModel.hasChanges)

        viewModel.hasChanges = true
        viewModel.updateHasChanges()
        XCTAssertTrue(viewModel.hasChanges)
    }

    // MARK: - Cape selection

    func testHandleCapeSelection_nilImageURL_clearsCapeImageState() {
        let viewModel = makeViewModel()
        viewModel.selectedCapeId = "cape-1"
        viewModel.selectedCapeImageURL = "https://example.com/cape.png"
        viewModel.selectedCapeLocalPath = "/tmp/cape.png"
        viewModel.selectedCapeImage = NSImage(size: NSSize(width: 1, height: 1))
        viewModel.loadCapeTask = Task { }

        viewModel.handleCapeSelection(id: nil, imageURL: nil, resolvedPlayer: nil)

        XCTAssertNil(viewModel.loadCapeTask)
        XCTAssertNil(viewModel.selectedCapeImageURL)
        XCTAssertNil(viewModel.selectedCapeLocalPath)
        XCTAssertNil(viewModel.selectedCapeImage)
        XCTAssertEqual(viewModel.selectedCapeId, "cape-1")
    }

    func testHandleCapeSelection_withImageURL_resetsLocalPathAndUpdatesChanges() async {
        let viewModel = makeViewModel()
        viewModel.selectedCapeId = "cape-2"
        viewModel.selectedCapeLocalPath = "/tmp/old-cape.png"
        viewModel.selectedCapeImage = NSImage(size: NSSize(width: 1, height: 1))

        viewModel.handleCapeSelection(id: "cape-2", imageURL: "", resolvedPlayer: nil)

        XCTAssertEqual(viewModel.selectedCapeImageURL, "")
        XCTAssertNil(viewModel.selectedCapeLocalPath)
        XCTAssertNil(viewModel.selectedCapeImage)
        XCTAssertTrue(viewModel.hasChanges)
        XCTAssertNotNil(viewModel.downloadCapeTask)

        // The empty URL cannot be parsed, so the download task finishes without network access.
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertNil(viewModel.selectedCapeImage)
        viewModel.clearAllData()
    }

    func testHandleCapeSelection_withNilIDAndImageURL_clearsCapeImage() {
        let viewModel = makeViewModel()
        viewModel.selectedCapeImageURL = "https://example.com/cape.png"
        viewModel.selectedCapeImage = NSImage(size: NSSize(width: 1, height: 1))

        viewModel.handleCapeSelection(id: nil, imageURL: "https://example.com/cape.png", resolvedPlayer: nil)

        XCTAssertNil(viewModel.selectedCapeImageURL)
        XCTAssertNil(viewModel.selectedCapeLocalPath)
        XCTAssertNil(viewModel.selectedCapeImage)
    }

    // MARK: - Skin library selection

    func testSelectSkinLibraryItem_missingFile_leavesStateUnchanged() async {
        let viewModel = makeViewModel()
        let item = SkinLibraryItem(
            originalFileName: "missing.png",
            sha1: "missing-\(UUID().uuidString)",
            model: .slim,
            lastUsedAt: Date(),
        )

        viewModel.selectSkinLibraryItem(item)
        try? await Task.sleep(for: .milliseconds(150))

        XCTAssertNil(viewModel.selectedSkinData)
        XCTAssertNil(viewModel.selectedSkinImage)
        XCTAssertNil(viewModel.selectedSkinPath)
        XCTAssertEqual(viewModel.currentModel, .classic)
        XCTAssertFalse(viewModel.hasChanges)
    }

    func testSelectSkinLibraryItem_validFile_updatesModelAndSkin() async throws {
        let viewModel = makeViewModel()
        let item = SkinLibraryItem(
            originalFileName: "library-skin.png",
            sha1: "test-\(UUID().uuidString)",
            model: .slim,
            lastUsedAt: Date(),
        )
        let fileURL = item.fileURL
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true,
        )
        try makePNGData().write(to: fileURL)
        defer { try? FileManager.default.removeItem(at: fileURL) }

        viewModel.selectSkinLibraryItem(item)
        let updated = await waitUntil { viewModel.selectedSkinData != nil }

        XCTAssertTrue(updated)
        XCTAssertEqual(viewModel.currentModel, .slim)
        XCTAssertEqual(viewModel.selectedSkinData?.isPNG, true)
        XCTAssertNotNil(viewModel.selectedSkinImage)
        XCTAssertNotNil(viewModel.selectedSkinPath)
        XCTAssertTrue(viewModel.hasChanges)

        viewModel.clearAllData()
    }

    // MARK: - Cleanup

    func testClearAllData_resetsStateAndCancelsTasks() {
        let viewModel = makeViewModel()
        let loadCape = makePendingTask()
        let loadSkin = makePendingTask()
        let downloadCape = makePendingTask()
        let resetSkin = makePendingTask()
        let applyChanges = makePendingTask()

        viewModel.loadCapeTask = loadCape
        viewModel.loadSkinImageTask = loadSkin
        viewModel.downloadCapeTask = downloadCape
        viewModel.resetSkinTask = resetSkin
        viewModel.applyChangesTask = applyChanges
        viewModel.selectedSkinPath = "/tmp/skin.png"
        viewModel.selectedCapeLocalPath = "/tmp/cape.png"
        viewModel.currentModel = .slim
        viewModel.hasChanges = true
        viewModel.isApplyingChanges = true
        viewModel.isResettingSkin = true

        viewModel.clearAllData()

        XCTAssertTrue(loadCape.isCancelled)
        XCTAssertTrue(loadSkin.isCancelled)
        XCTAssertTrue(downloadCape.isCancelled)
        XCTAssertTrue(resetSkin.isCancelled)
        XCTAssertTrue(applyChanges.isCancelled)
        XCTAssertNil(viewModel.loadCapeTask)
        XCTAssertNil(viewModel.loadSkinImageTask)
        XCTAssertNil(viewModel.downloadCapeTask)
        XCTAssertNil(viewModel.resetSkinTask)
        XCTAssertNil(viewModel.applyChangesTask)
        XCTAssertEqual(viewModel.currentModel, .classic)
        XCTAssertFalse(viewModel.hasChanges)
        XCTAssertFalse(viewModel.isApplyingChanges)
        XCTAssertFalse(viewModel.isResettingSkin)
        XCTAssertNil(viewModel.selectedSkinPath)
        XCTAssertNil(viewModel.selectedCapeLocalPath)
    }

    func testDeleteTemporarySkinFile_deletesManagedTemporaryFile() async throws {
        let temporary = try TemporaryFile(
            purpose: .playerSkin,
            fileName: "test-skin-\(UUID().uuidString).png",
        )
        try makePNGData().write(to: temporary.url)
        defer { temporary.remove() }

        let viewModel = makeViewModel()
        viewModel.selectedSkinPath = temporary.url.path
        viewModel.deleteTemporarySkinFile()

        let deleted = await waitUntil { !FileManager.default.fileExists(atPath: temporary.url.path) }
        XCTAssertTrue(deleted)
    }

    func testDeleteTemporarySkinFile_ignoresNonTemporaryFile() async throws {
        let directory = try TestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("skin.png")
        try makePNGData().write(to: fileURL)

        let viewModel = makeViewModel()
        viewModel.selectedSkinPath = fileURL.path
        viewModel.deleteTemporarySkinFile()

        try? await Task.sleep(for: .milliseconds(100))
        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL.path))
    }

    func testDeleteTemporaryCapeFile_deletesManagedTemporaryFile() async throws {
        let temporary = try TemporaryFile(
            purpose: .playerCape,
            fileName: "test-cape-\(UUID().uuidString).png",
        )
        try makePNGData().write(to: temporary.url)
        defer { temporary.remove() }

        let viewModel = makeViewModel()
        viewModel.selectedCapeLocalPath = temporary.url.path
        viewModel.deleteTemporaryCapeFile()

        let deleted = await waitUntil { !FileManager.default.fileExists(atPath: temporary.url.path) }
        XCTAssertTrue(deleted)
    }

    func testDeleteTemporaryCapeFile_ignoresNonTemporaryFile() async throws {
        let directory = try TestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("cape.png")
        try makePNGData().write(to: fileURL)

        let viewModel = makeViewModel()
        viewModel.selectedCapeLocalPath = fileURL.path
        viewModel.deleteTemporaryCapeFile()

        try? await Task.sleep(for: .milliseconds(100))
        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL.path))
    }

    func testDeleteTemporaryFiles_deletesBothSkinAndCapeFiles() async throws {
        let skinTemporary = try TemporaryFile(
            purpose: .playerSkin,
            fileName: "test-skin-\(UUID().uuidString).png",
        )
        let capeTemporary = try TemporaryFile(
            purpose: .playerCape,
            fileName: "test-cape-\(UUID().uuidString).png",
        )
        try makePNGData().write(to: skinTemporary.url)
        try makePNGData().write(to: capeTemporary.url)
        defer {
            skinTemporary.remove()
            capeTemporary.remove()
        }

        let viewModel = makeViewModel()
        viewModel.selectedSkinPath = skinTemporary.url.path
        viewModel.selectedCapeLocalPath = capeTemporary.url.path
        viewModel.deleteTemporaryFiles()

        let deleted = await waitUntil {
            !FileManager.default.fileExists(atPath: skinTemporary.url.path)
                && !FileManager.default.fileExists(atPath: capeTemporary.url.path)
        }
        XCTAssertTrue(deleted)
    }

    // MARK: - Skin import and image decoding

    func testProcessSkinData_validPNG_updatesState() async {
        let viewModel = makeViewModel()
        let data = makePNGData()

        await viewModel.processSkinData(data, filePath: "/tmp/example-skin.png")

        XCTAssertEqual(viewModel.selectedSkinData, data)
        XCTAssertNotNil(viewModel.selectedSkinImage)
        XCTAssertEqual(viewModel.selectedSkinPath, "/tmp/example-skin.png")
        XCTAssertTrue(viewModel.hasChanges)
    }

    func testProcessSkinData_nonPNGData_isIgnored() async {
        let viewModel = makeViewModel()

        await viewModel.processSkinData(Data("not a png".utf8), filePath: "/tmp/example-skin.png")

        XCTAssertNil(viewModel.selectedSkinData)
        XCTAssertNil(viewModel.selectedSkinImage)
        XCTAssertNil(viewModel.selectedSkinPath)
        XCTAssertFalse(viewModel.hasChanges)
    }

    func testProcessSkinData_pngHeaderOnly_storesDataWithoutImage() async {
        let viewModel = makeViewModel()
        let headerOnly = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])

        await viewModel.processSkinData(headerOnly)

        XCTAssertEqual(viewModel.selectedSkinData, headerOnly)
        XCTAssertNil(viewModel.selectedSkinImage)
        XCTAssertTrue(viewModel.hasChanges)
    }

    func testHandleFileSelection_failure_isIgnored() async {
        let viewModel = makeViewModel()

        viewModel.handleFileSelection(.failure(NSError(domain: "test", code: 1)))
        try? await Task.sleep(for: .milliseconds(50))

        XCTAssertNil(viewModel.selectedSkinData)
        XCTAssertFalse(viewModel.hasChanges)
    }

    func testHandleDrop_emptyProviders_returnsFalse() {
        let viewModel = makeViewModel()
        XCTAssertFalse(viewModel.handleDrop([]))
    }

    func testHandleDrop_nonEmptyProviders_returnsTrue() async {
        let viewModel = makeViewModel()
        let provider = NSItemProvider()

        XCTAssertTrue(viewModel.handleDrop([provider]))
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertNil(viewModel.selectedSkinData)
    }

    func testHandleSkinDroppedImage_validImage_updatesState() async {
        let viewModel = makeViewModel()
        guard let image = makeNSImage() else {
            XCTFail("Failed to build a test NSImage")
            return
        }

        viewModel.handleSkinDroppedImage(image)
        let updated = await waitUntil { viewModel.selectedSkinData != nil }

        XCTAssertTrue(updated)
        XCTAssertNotNil(viewModel.selectedSkinImage)
        XCTAssertNotNil(viewModel.selectedSkinPath)
        XCTAssertEqual(viewModel.selectedSkinData?.isPNG, true)
        XCTAssertTrue(viewModel.hasChanges)

        viewModel.clearAllData()
    }

    func testDecodeCGImage_fromValidData_returnsImage() async {
        let image = await SkinToolDetailViewModel.decodeCGImage(from: makePNGData())
        XCTAssertNotNil(image)
    }

    func testDecodeCGImage_fromInvalidData_returnsNil() async {
        let image = await SkinToolDetailViewModel.decodeCGImage(from: Data("not an image".utf8))
        XCTAssertNil(image)
    }

    func testDecodeCGImage_atValidFile_returnsImage() async throws {
        let directory = try TestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("skin.png")
        try makePNGData().write(to: fileURL)

        let image = await SkinToolDetailViewModel.decodeCGImage(at: fileURL)
        XCTAssertNotNil(image)
    }

    func testDecodeCGImage_atMissingFile_returnsNil() async throws {
        let directory = try TestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("missing.png")

        let image = await SkinToolDetailViewModel.decodeCGImage(at: fileURL)
        XCTAssertNil(image)
    }

    func testSaveTempSkinFile_writesDataToTemporaryDirectory() throws {
        let data = makePNGData()
        let url = SkinToolDetailViewModel.saveTempSkinFile(data: data)

        XCTAssertNotNil(url)
        guard let url else { return }
        defer { try? FileManager.default.removeItem(at: url) }

        XCTAssertTrue(TemporaryFile.isTemporary(url))
        XCTAssertEqual(try Data(contentsOf: url), data)
    }

    func testSaveTempCapeFile_writesDataToTemporaryDirectory() async throws {
        let data = makePNGData()
        let url = try await SkinToolDetailViewModel.saveTempCapeFile(data)

        defer { try? FileManager.default.removeItem(at: url) }

        XCTAssertTrue(TemporaryFile.isTemporary(url))
        XCTAssertEqual(try Data(contentsOf: url), data)
    }

    // MARK: - Credential loading

    func testPlayerWithCredentialIfNeeded_offlinePlayer_returnsSamePlayer() async {
        let viewModel = makeViewModel()
        let player = makeOfflinePlayer()

        let result = await viewModel.playerWithCredentialIfNeeded(player)

        XCTAssertEqual(result, player)
    }

    // MARK: - Skin and cape changes

    func testHandleSkinChanges_noChanges_returnsTrue() async {
        let viewModel = makeViewModel()

        let result = await viewModel.handleSkinChanges(player: makeOfflinePlayer())

        XCTAssertTrue(result)
    }

    func testHandleSkinChanges_modelChangedWithoutSelectedData_returnsFalse() async {
        let viewModel = makeViewModel()
        viewModel.currentModel = .slim

        let result = await viewModel.handleSkinChanges(player: makeOfflinePlayer())

        XCTAssertFalse(result)
    }

    func testHandleSkinChanges_cancelledTask_returnsFalse() async {
        let viewModel = makeViewModel()
        viewModel.selectedSkinData = makePNGData()
        let player = makeOfflinePlayer()

        let task = Task { () -> Bool in
            withUnsafeCurrentTask { $0?.cancel() }
            return await viewModel.handleSkinChanges(player: player)
        }
        let result = await task.value

        XCTAssertFalse(result)
    }

    func testHandleCapeChanges_noSelectionDifference_returnsTrue() async {
        let viewModel = makeViewModel()

        let result = await viewModel.handleCapeChanges(player: makeOfflinePlayer())

        XCTAssertTrue(result)
    }

    func testHandleCapeChanges_sameCapeAsActive_returnsTrue() async {
        let viewModel = makeViewModel()
        viewModel.playerProfile = makeProfile(capes: [
            Cape(id: "cape-1", state: "ACTIVE", url: "https://example.com/1.png", alias: nil),
        ])
        viewModel.selectedCapeId = "cape-1"

        let result = await viewModel.handleCapeChanges(player: makeOfflinePlayer())

        XCTAssertTrue(result)
    }

    func testHandleCapeChanges_cancelledTask_returnsFalse() async {
        let viewModel = makeViewModel()
        viewModel.selectedCapeId = "cape-2"
        let player = makeOfflinePlayer()

        let task = Task { () -> Bool in
            withUnsafeCurrentTask { $0?.cancel() }
            return await viewModel.handleCapeChanges(player: player)
        }
        let result = await task.value

        XCTAssertFalse(result)
    }

    func testUploadCurrentSkinWithNewModel_invalidURL_returnsFalse() async {
        let viewModel = makeViewModel()

        let result = await viewModel.uploadCurrentSkinWithNewModel(
            skinURL: "",
            player: makeOfflinePlayer(),
        )

        XCTAssertFalse(result)
    }

    func testUploadCurrentSkinWithNewModel_cancelledTask_returnsFalse() async {
        let viewModel = makeViewModel()
        let player = makeOfflinePlayer()

        let task = Task { () -> Bool in
            withUnsafeCurrentTask { $0?.cancel() }
            return await viewModel.uploadCurrentSkinWithNewModel(
                skinURL: "https://example.com/skin.png",
                player: player,
            )
        }
        let result = await task.value

        XCTAssertFalse(result)
    }

    // MARK: - Apply and reset operations

    func testResetSkin_whenOperationInProgress_isIgnored() {
        let viewModel = makeViewModel()
        viewModel.isApplyingChanges = true

        viewModel.resetSkin(resolvedPlayer: nil)

        XCTAssertFalse(viewModel.isResettingSkin)
        XCTAssertNil(viewModel.resetSkinTask)
    }

    func testResetSkin_withNilPlayer_resetsFlagAfterTask() async {
        let viewModel = makeViewModel()

        viewModel.resetSkin(resolvedPlayer: nil)
        XCTAssertTrue(viewModel.isResettingSkin)

        let finished = await waitUntil { !viewModel.isResettingSkin }
        XCTAssertTrue(finished)
    }

    func testApplyChanges_whenOperationInProgress_isIgnored() {
        let viewModel = makeViewModel()
        viewModel.isResettingSkin = true
        var called = false

        viewModel.applyChanges(resolvedPlayer: nil) { called = true }

        XCTAssertFalse(viewModel.isApplyingChanges)
        XCTAssertNil(viewModel.applyChangesTask)
        XCTAssertFalse(called)
    }

    func testApplyChanges_withNilPlayer_doesNotCallSuccess() async {
        let viewModel = makeViewModel()
        var called = false

        viewModel.applyChanges(resolvedPlayer: nil) { called = true }
        let finished = await waitUntil { !viewModel.isApplyingChanges }

        XCTAssertTrue(finished)
        XCTAssertFalse(called)
    }

    func testApplyChanges_offlinePlayer_withNoChanges_callsSuccess() async {
        let viewModel = makeViewModel()
        let success = expectation(description: "onAllSuccess called")

        viewModel.applyChanges(resolvedPlayer: makeOfflinePlayer()) {
            success.fulfill()
        }
        await fulfillment(of: [success], timeout: 2)

        let finished = await waitUntil { !viewModel.isApplyingChanges }
        XCTAssertTrue(finished)
    }

    // MARK: - Skin render image loading

    func testLoadCurrentSkinRenderImageIfNeeded_withSelectedSkin_doesNotStartTask() {
        let viewModel = makeViewModel()
        viewModel.selectedSkinPath = "/tmp/skin.png"
        viewModel.publicSkinInfo = makeSkinInfo(skinURL: "https://example.com/skin.png")

        viewModel.loadCurrentSkinRenderImageIfNeeded(resolvedPlayer: nil)

        XCTAssertNil(viewModel.loadSkinImageTask)
    }

    func testLoadCurrentSkinRenderImageIfNeeded_withoutSkinURL_doesNotStartTask() {
        let viewModel = makeViewModel()
        viewModel.publicSkinInfo = makeSkinInfo(skinURL: nil)

        viewModel.loadCurrentSkinRenderImageIfNeeded(resolvedPlayer: nil)

        XCTAssertNil(viewModel.loadSkinImageTask)
    }

    func testLoadCurrentSkinRenderImageIfNeeded_emptySkinURL_doesNotStartTask() {
        let viewModel = makeViewModel()
        viewModel.publicSkinInfo = makeSkinInfo(skinURL: "")

        viewModel.loadCurrentSkinRenderImageIfNeeded(resolvedPlayer: nil)

        XCTAssertNil(viewModel.loadSkinImageTask)
    }

    // MARK: - Active cape loading

    func testLoadCurrentActiveCapeIfNeeded_noActiveCape_clearsCapeImage() async {
        let viewModel = makeViewModel()
        viewModel.selectedCapeImageURL = "https://example.com/cape.png"
        viewModel.selectedCapeLocalPath = "/tmp/cape.png"
        viewModel.selectedCapeImage = NSImage(size: NSSize(width: 1, height: 1))

        await viewModel.loadCurrentActiveCapeIfNeeded(from: makeProfile(), resolvedPlayer: nil)

        XCTAssertNil(viewModel.selectedCapeImageURL)
        XCTAssertNil(viewModel.selectedCapeLocalPath)
        XCTAssertNil(viewModel.selectedCapeImage)
    }

    func testLoadCurrentActiveCapeIfNeeded_manualSelectionDiffersFromActive_returnsEarly() async {
        let viewModel = makeViewModel()
        viewModel.selectedCapeId = "cape-other"
        viewModel.selectedCapeImageURL = "https://example.com/keep.png"
        let profile = makeProfile(capes: [
            Cape(id: "cape-active", state: "ACTIVE", url: "https://example.com/cape.png", alias: nil),
        ])

        await viewModel.loadCurrentActiveCapeIfNeeded(from: profile, resolvedPlayer: nil)

        XCTAssertEqual(viewModel.selectedCapeImageURL, "https://example.com/keep.png")
    }

    func testLoadCurrentActiveCapeIfNeeded_emptyCapeURL_fallsBackToActiveCape() async {
        let viewModel = makeViewModel()
        viewModel.publicSkinInfo = makeSkinInfo(capeURL: "")
        let profile = makeProfile(capes: [
            Cape(id: "cape-active", state: "ACTIVE", url: "", alias: nil),
        ])

        await viewModel.loadCurrentActiveCapeIfNeeded(from: profile, resolvedPlayer: nil)

        XCTAssertEqual(viewModel.selectedCapeImageURL, "")
        XCTAssertNil(viewModel.selectedCapeImage)
    }

    func testLoadCurrentActiveCapeIfNeeded_manualSelectionMatchesActive_loadsActiveCape() async {
        let viewModel = makeViewModel()
        viewModel.selectedCapeId = "cape-active"
        let profile = makeProfile(capes: [
            Cape(id: "cape-active", state: "ACTIVE", url: "", alias: nil),
        ])

        await viewModel.loadCurrentActiveCapeIfNeeded(from: profile, resolvedPlayer: nil)

        XCTAssertEqual(viewModel.selectedCapeImageURL, "")
        XCTAssertNil(viewModel.selectedCapeImage)
    }

    func testDownloadCapeTextureAndSetImage_usesCachedLocalFile() async throws {
        let directory = try TestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("cached-cape.png")
        try makePNGData().write(to: fileURL)

        let viewModel = makeViewModel()
        viewModel.selectedCapeImageURL = "https://example.com/cape.png"
        viewModel.selectedCapeLocalPath = fileURL.path

        await viewModel.downloadCapeTextureAndSetImage(
            from: "https://example.com/cape.png",
            resolvedPlayer: nil,
        )

        XCTAssertNotNil(viewModel.selectedCapeImage)
    }

    func testDownloadCapeTextureAndSetImage_emptyURL_clearsImage() async {
        let viewModel = makeViewModel()
        viewModel.selectedCapeImage = NSImage(size: NSSize(width: 1, height: 1))

        await viewModel.downloadCapeTextureAndSetImage(from: "", resolvedPlayer: nil)

        XCTAssertNil(viewModel.selectedCapeImage)
    }
}
