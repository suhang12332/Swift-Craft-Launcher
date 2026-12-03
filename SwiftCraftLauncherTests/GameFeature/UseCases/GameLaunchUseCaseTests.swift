//
//  GameLaunchUseCaseTests.swift
//  SwiftCraftLauncherTests
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

@testable import SwiftCraftLauncher
import XCTest

@MainActor
final class GameLaunchUseCaseTests: XCTestCase {
    func testToggleWithMissingPlayerPresentsLaunchError() async {
        let errorHandler = DIContainer.shared.core.errorHandler
        errorHandler.clearCurrentError()
        errorHandler.errorHistory.removeAll()

        let useCase = GameLaunchUseCase(gameRepository: GameRepository())
        await useCase.toggleGameState(player: nil, game: makeGame())
        await Task.yield()

        XCTAssertEqual(errorHandler.currentError?.i18nKey, "sidebar.alert.no_player_for_launch.message")
        XCTAssertEqual(errorHandler.currentError?.titleKey, "sidebar.alert.no_player.title")
        errorHandler.clearCurrentError()
        errorHandler.errorHistory.removeAll()
    }

    func testToggleIgnoresLaunchWhileAlreadyLaunching() async throws {
        let sessionStore = DIContainer.shared.core.gameSessionStore
        let player = try Player(name: "ReentryTest")
        let game = makeGame()
        sessionStore.setGameLaunching(gameId: game.id, userId: player.id, isLaunching: true)
        defer {
            sessionStore.setGameLaunching(gameId: game.id, userId: player.id, isLaunching: false)
        }

        let useCase = GameLaunchUseCase(gameRepository: GameRepository())
        await useCase.toggleGameState(player: player, game: game)

        XCTAssertTrue(sessionStore.isGameLaunching(gameId: game.id, userId: player.id))
    }

    private func makeGame() -> GameVersionInfo {
        GameVersionInfo(
            gameName: "TestGame",
            gameIcon: "",
            gameVersion: "1.20.1",
            assetIndex: "17",
            modLoader: "vanilla",
        )
    }
}
