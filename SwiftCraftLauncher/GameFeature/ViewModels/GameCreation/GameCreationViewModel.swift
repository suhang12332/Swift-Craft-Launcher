//
//  GameCreationViewModel.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// View model for creating a new game instance, managing version selection, mod loader configuration, and game persistence.
@MainActor
@Observable
class GameCreationViewModel: BaseGameFormViewModel, GameFormContentViewModel {
    var selectedGameVersion = ""
    var versionTime = ""
    var selectedModLoader = GameLoader.vanilla.displayName {
        didSet {
            updateParentState()
        }
    }

    var selectedLoaderVersion = "" {
        didSet {
            updateDefaultGameName()
        }
    }

    var availableLoaderVersions: [String] = []
    var availableVersions: [String] = []
    var isLoadingLoaderVersions = false

    var pendingIconData: Data?
    var pendingIconURL: URL?
    var didInit = false

    override init(configuration: GameFormConfiguration) {
        super.init(configuration: configuration)
    }

    func setup(gameRepository: GameRepository) {
        self.gameRepository = gameRepository

        if !didInit {
            didInit = true
            Task {
                await initializeVersionPicker()
            }
        }
        updateParentState()
    }

    override func performInstallation() async {
        await saveGame()
    }

    override func computeIsFormValid() -> Bool {
        let isLoaderVersionValid = GameLoader.isVanilla(selectedModLoader) || !selectedLoaderVersion.isEmpty
        return gameNameValidator.isFormValid && isLoaderVersionValid && !isLoadingLoaderVersions
    }

    override func computeIsLoadingLoaderVersions() -> Bool {
        isLoadingLoaderVersions
    }

    var shouldShowProgress: Bool {
        gameInstaller.progress.isDownloading
    }

    var pendingIconURLForDisplay: URL? {
        pendingIconURL ?? URLConfig.API.GitHub.gameIcon(selectedModLoader)
    }

    /// Clears loaded version data when the add-game window closes.
    func clearLoadedVersionsOnClose() {
        if let pendingIconURL, TemporaryFile.isTemporary(pendingIconURL) {
            Task.detached(priority: .utility) {
                try? FileManager.default.removeItem(at: pendingIconURL)
            }
        }
        pendingIconData = nil
        pendingIconURL = nil

        availableVersions = []
        availableLoaderVersions = []
        selectedGameVersion = ""
        selectedLoaderVersion = ""
        versionTime = ""
        didInit = false
    }

    /// Cancels in-flight work and releases cached version data when the form closes.
    func cleanupOnDisappear() {
        if isCancellable {
            handleCancel()
        }
        clearLoadedVersionsOnClose()
    }
}
