//
//  AddOrDeleteResourceButtonViewModel+Sheets.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Extension providing sheet presentation and detail loading for `AddOrDeleteResourceButtonViewModel`.
extension AddOrDeleteResourceButtonViewModel {
    func updateButtonState(selectedItem: SidebarItem, scannedDetailIds: Set<String>) {
        installedKeys = scannedDetailIds
        guard case .game = selectedItem, AppConstants.validResourceTypes.contains(query.lowercased()),
              !installedKeys.isEmpty else {
            cancelInstallationCheck()
            addButtonState = .idle
            return
        }

        if let candidateKeys {
            applyInstallationState(candidateKeys)
            return
        }

        // While versions are loading, only replace the local keys to match against the result.
        guard installationCheck == nil else { return }
        addButtonState = .loading
        installationCheck = Task {
            do {
                let keys = try await loadCandidateKeys()
                guard !Task.isCancelled else { return }
                candidateKeys = keys
                applyInstallationState(keys)
            } catch {
                guard !Task.isCancelled else { return }
                AppLog.resource.error("Failed to check resource installation: \(error.localizedDescription)")
                addButtonState = .idle
            }
            installationCheck = nil
        }
    }

    private func applyInstallationState(_ keys: Set<String>) {
        addButtonState = keys.isDisjoint(with: installedKeys) ? .idle : .installed
    }

    func cancelInstallationCheck() {
        installationCheck?.cancel()
        installationCheck = nil
    }

    func onGlobalResourceSheetDismiss() {
        addButtonState = .idle
        preloadedDetail = nil
        preloadedCompatibleGames = .init()
    }

    func onModPackInstallSheetDismiss() {
        addButtonState = .idle
        preloadedDetail = nil
    }

    func onGameResourceInstallSheetDismiss() {
        isUpdateButtonLoading = false

        if !hasDownloadedInSheet {
            if oldFileNameForUpdate == nil {
                addButtonState = .idle
            }
            oldFileNameForUpdate = nil
        }

        hasDownloadedInSheet = false
        preloadedDetail = nil
    }

    func loadProjectDetailBeforeOpeningSheet() async {
        defer { addButtonState = .idle }

        guard let gameRepository else {
            return
        }

        guard let result = await ResourceDetailLoader.loadProjectDetail(
            projectId: project.projectId,
            gameRepository: gameRepository,
            resourceType: query,
        ) else {
            return
        }

        preloadedDetail = result.detail
        preloadedCompatibleGames = result.compatibleGames

        if preloadedCompatibleGames.isEmpty {
            DIContainer.shared.ui.gameDialogsPresenter.resourcePreconditionAlert = .noCompatibleGame
        } else {
            showGlobalResourceSheet = true
        }
    }

    func loadModPackDetailBeforeOpeningSheet() async {
        defer { addButtonState = .idle }

        guard let detail = await ResourceDetailLoader.loadModPackDetail(projectId: project.projectId) else { return }
        preloadedDetail = detail
        showModPackInstallSheet = true
    }

    func loadGameResourceInstallDetailBeforeOpeningSheet() async {
        guard gameInfo != nil else {
            addButtonState = .idle
            return
        }

        defer {
            isUpdateButtonLoading = false
            if oldFileNameForUpdate == nil {
                addButtonState = .idle
            }
        }

        hasDownloadedInSheet = false

        guard let gameRepository,
              let result = await ResourceDetailLoader.loadProjectDetail(
                  projectId: project.projectId,
                  gameRepository: gameRepository,
                  resourceType: query,
                  skipCompatibleGameResolution: true,
              )
        else { return }

        preloadedDetail = result.detail
        if preloadedDetail != nil {
            showGameResourceInstallSheet = true
        }
    }
}
