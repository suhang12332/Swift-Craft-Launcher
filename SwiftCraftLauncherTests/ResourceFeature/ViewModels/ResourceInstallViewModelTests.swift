//
//  ResourceInstallViewModelTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import XCTest

@MainActor
final class ResourceInstallViewModelTests: XCTestCase {
    func testFixedGame_isSelectedAndResolved() {
        let game = makeGame()
        let viewModel = makeViewModel(fixedGame: game)

        XCTAssertEqual(viewModel.selectedGame?.gameName, game.gameName)
        XCTAssertEqual(viewModel.resolvedGame?.gameName, game.gameName)
    }

    func testFixedGame_isRestoredAfterCleanup() {
        let game = makeGame()
        let viewModel = makeViewModel(fixedGame: game)

        viewModel.selectedGame = makeGame(name: "Other Game")
        viewModel.mainVersionId = "version-id"
        viewModel.dependencyState.isLoading = true

        viewModel.cleanup()

        XCTAssertEqual(viewModel.selectedGame?.gameName, game.gameName)
        XCTAssertNil(viewModel.selectedVersion)
        XCTAssertTrue(viewModel.availableVersions.isEmpty)
        XCTAssertEqual(viewModel.mainVersionId, "")
        XCTAssertFalse(viewModel.dependencyState.isLoading)
        XCTAssertTrue(viewModel.dependencyState.dependencies.isEmpty)
    }

    func testNoFixedGame_startsWithNoSelection() {
        let viewModel = makeViewModel(fixedGame: nil)

        XCTAssertNil(viewModel.selectedGame)
        XCTAssertNil(viewModel.resolvedGame)
        XCTAssertTrue(viewModel.hasCompatibleGames)
        XCTAssertFalse(viewModel.isUpdateMode)
    }

    func testGlobalSheetReusesHashesPerGameUntilCleanup() async {
        let first = makeGame(name: UUID().uuidString)
        let second = makeGame(name: UUID().uuidString)
        let viewModel = ResourceInstallViewModel(
            project: makeProject(),
            resourceType: ResourceType.mod.rawValue,
            fixedGame: nil,
            modHashes: [first.id: ["alpha"], second.id: ["beta"]],
        )

        for game in [first, second, first] {
            let hashes = await viewModel.installedModHashes(for: game)
            XCTAssertEqual(hashes, game.id == first.id ? ["alpha"] : ["beta"])
        }
        viewModel.cleanup()
        let afterDismissal = await viewModel.installedModHashes(for: first)
        XCTAssertTrue(afterDismissal.isEmpty)
    }

    func testOnVersionChanged_nonMod_clearsDependencyState() {
        let viewModel = makeViewModel(
            resourceType: ResourceType.resourcepack.rawValue,
            fixedGame: makeGame(),
        )
        viewModel.dependencyState.isLoading = true

        viewModel.onVersionChanged(nil)

        XCTAssertNil(viewModel.selectedVersion)
        XCTAssertFalse(viewModel.dependencyState.isLoading)
        XCTAssertTrue(viewModel.dependencyState.dependencies.isEmpty)
    }

    func testInstallSingleResource_withoutGame_doesNotStart() {
        let viewModel = makeViewModel(fixedGame: nil)
        var dismissed = false

        viewModel.installSingleResource {
            dismissed = true
        }

        XCTAssertFalse(viewModel.isDownloadingAll)
        XCTAssertFalse(dismissed)
    }

    func testConfiguration_defaults() {
        let configuration = ResourceInstallViewModel.Configuration()

        XCTAssertFalse(configuration.isUpdateMode)
        XCTAssertTrue(configuration.hasCompatibleGames)
        XCTAssertFalse(configuration.dismissOnFailure)
        XCTAssertNil(configuration.onSuccess)
    }

    func testIsInstallLoading_coversVersionDownloadAndDependencyLoading() {
        let viewModel = makeViewModel(fixedGame: makeGame())
        XCTAssertFalse(viewModel.isInstallLoading)

        viewModel.isLoadingVersions = true
        XCTAssertTrue(viewModel.isInstallLoading)

        viewModel.isLoadingVersions = false
        viewModel.dependencyState.isLoading = true
        XCTAssertTrue(viewModel.isInstallLoading)

        viewModel.dependencyState.isLoading = false
        viewModel.isDownloadingAll = true
        XCTAssertTrue(viewModel.isInstallLoading)
    }

    func testCleanup_clearsVersionLoading() {
        let viewModel = makeViewModel(fixedGame: makeGame())
        viewModel.isLoadingVersions = true

        viewModel.cleanup()

        XCTAssertFalse(viewModel.isLoadingVersions)
    }

    func testInstallationCheckReusesCandidatesAndMatchesMostRecentHashes() async {
        let game = makeGame()
        let item = SidebarItem.game(game.id)
        var requests = 0

        let loadCandidates: @MainActor () async throws -> Set<String> = {
            requests += 1
            return ["compatible"]
        }

        let button = AddOrDeleteResourceButtonViewModel(
            project: makeProject(),
            loadCandidateKeys: loadCandidates,
            gameInfo: game,
            query: ResourceType.mod.rawValue,
            type: true,
            onToggleDisableState: nil,
        ) { _ in }

        button.updateButtonState(selectedItem: item, scannedDetailIds: [])
        XCTAssertNil(button.installationCheck)
        button.updateButtonState(selectedItem: item, scannedDetailIds: ["other"])
        button.updateButtonState(selectedItem: item, scannedDetailIds: ["compatible"])
        await button.installationCheck?.value
        XCTAssertEqual(button.addButtonState, .installed)

        button.updateButtonState(selectedItem: item, scannedDetailIds: ["other"])
        XCTAssertEqual(button.addButtonState, .idle)
        button.updateButtonState(selectedItem: item, scannedDetailIds: [])
        button.updateButtonState(selectedItem: item, scannedDetailIds: ["compatible"])
        XCTAssertEqual(button.addButtonState, .installed)
        XCTAssertNil(button.installationCheck)
        XCTAssertEqual(requests, 1)
    }

    func testInstallationCheckIdentityUsesEffectiveGameFilters() {
        let game = makeGame()
        func checker(_ versions: [String], _ loaders: [String]) -> ResourceInstallationChecker {
            ResourceInstallationChecker(
                project: makeProject(),
                resourceType: ResourceType.mod.rawValue,
                selectedVersions: versions,
                selectedLoaders: loaders,
                gameInfo: game,
            )
        }

        let defaults = checker([], [])
        XCTAssertEqual(defaults, checker([game.gameVersion], [game.modLoader.uppercased()]))
        XCTAssertNotEqual(defaults, checker(["1.21"], []))
        XCTAssertNotEqual(defaults, checker([], ["forge"]))
    }

    private func makeViewModel(
        resourceType: String = ResourceType.mod.rawValue,
        fixedGame: GameVersionInfo?,
    ) -> ResourceInstallViewModel {
        ResourceInstallViewModel(
            project: makeProject(),
            resourceType: resourceType,
            fixedGame: fixedGame,
        )
    }

    private func makeProject() -> ModrinthProject {
        ModrinthProject(
            projectId: "project-id",
            projectType: "mod",
            slug: "test-project",
            author: "author",
            title: "Test Project",
            description: "",
            categories: [],
            displayCategories: [],
            versions: ["1.20.1"],
            downloads: 0,
            follows: 0,
            iconUrl: nil,
            license: "",
            clientSide: "required",
            serverSide: "required",
            fileName: nil,
        )
    }

    private func makeGame(name: String = "Test Game") -> GameVersionInfo {
        GameVersionInfo(
            id: UUID(),
            gameName: name,
            gameIcon: AppConstants.defaultGameIcon,
            gameVersion: "1.20.1",
            assetIndex: "",
            modLoader: GameLoader.fabric.displayName,
        )
    }
}
