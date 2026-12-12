//
//  AddOrDeleteResourceButtonViewModel.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import Observation
import SwiftUI

/// View model that manages the add, delete, and update actions for a Modrinth resource button.
@MainActor
@Observable
final class AddOrDeleteResourceButtonViewModel {
    var addButtonState: ModrinthDetailCardView.AddButtonState = .idle
    @ObservationIgnored var installationCheck: Task<Void, Never>?
    @ObservationIgnored var candidateKeys: Set<String>?
    @ObservationIgnored var installedKeys: Set<String> = []
    var isUpdateButtonLoading = false
    var projectPendingDeletion: ModrinthProject?

    var showGlobalResourceSheet = false
    var showModPackInstallSheet = false
    var showGameResourceInstallSheet = false

    var preloadedDetail: ModrinthProjectDetail?
    var preloadedCompatibleGames = GlobalInstallOptions()

    var isDisabled = false
    var currentFileName: String?
    var hasDownloadedInSheet = false
    var oldFileNameForUpdate: String?

    let project: ModrinthProject
    let loadCandidateKeys: @MainActor () async throws -> Set<String>
    let gameInfo: GameVersionInfo?
    let query: String
    let type: Bool

    let onToggleDisableState: ((String, String) -> Void)?
    let setIsResourceDisabled: (Bool) -> Void

    var gameRepository: GameRepository?
    var playerListViewModel: PlayerListViewModel?

    init(
        project: ModrinthProject,
        loadCandidateKeys: @escaping @MainActor () async throws -> Set<String>,
        gameInfo: GameVersionInfo?,
        query: String,
        type: Bool,
        onToggleDisableState: ((String, String) -> Void)?,
        setIsResourceDisabled: @escaping (Bool) -> Void,
    ) {
        self.project = project
        self.loadCandidateKeys = loadCandidateKeys
        self.gameInfo = gameInfo
        self.query = query
        self.type = type
        self.onToggleDisableState = onToggleDisableState
        self.setIsResourceDisabled = setIsResourceDisabled
    }

    func setDependencies(
        gameRepository: GameRepository,
        playerListViewModel: PlayerListViewModel,
    ) {
        self.gameRepository = gameRepository
        self.playerListViewModel = playerListViewModel
    }

    var effectiveFileName: String? {
        currentFileName ?? project.fileName
    }

    func syncDisableState(using fileName: String?) {
        isDisabled = ResourceEnableDisableManager.isDisabled(fileName: fileName)
        setIsResourceDisabled(isDisabled)
    }
}
