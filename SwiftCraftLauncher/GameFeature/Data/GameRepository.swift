//
//  GameRepository.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import Observation

/// A repository that manages the persistence and retrieval of game version information.
///
/// `GameRepository` serves as the primary data access layer for game instances,
/// coordinating between the local SQLite database and the in-memory cache.
@MainActor
@Observable
class GameRepository {
    /// A dictionary of game instances keyed by their working path.
    private(set) var gamesByWorkingPath: [String: [GameVersionInfo]] = [:]

    /// A dictionary of corrupted game names keyed by their working path.
    ///
    /// A game is considered corrupted when its database record and local directory
    /// are inconsistent.
    private(set) var corruptedGamesByWorkingPath: [String: [String]] = [:]

    /// All working paths and their associated game counts from the database.
    private(set) var workingPathOptions: [(path: String, count: Int)] = []

    /// The workspace applied after debouncing settings changes.
    private(set) var activeWorkingPath: String

    var games: [GameVersionInfo] {
        gamesByWorkingPath[settings.currentWorkingPath] ?? []
    }

    /// The corrupted game names for the current working path.
    var corruptedGames: [String] {
        corruptedGamesByWorkingPath[settings.currentWorkingPath] ?? []
    }

    private let settings = DIContainer.shared.ui.generalSettingsManager

    /// The backing store.
    ///
    /// `nonisolated` so database work can be performed off the main actor via
    /// `Task.detached`; `GameVersionDatabase` is safe to use from any thread.
    nonisolated let database: GameVersionDatabase
    private var workspaceResourceWatcher: ModsDirectoryTreeWatcher?
    private var initialLoadTask: Task<Void, Never>?
    private var workspaceSwitchTask: Task<Void, Never>?
    private var hasLoadedInitialData = false

    /// Creates a game repository.
    init() {
        database = GameVersionDatabase(dbPath: AppPaths.gameVersionDatabase.path)

        activeWorkingPath = settings.currentWorkingPath

        observeWorkingPath()
    }

    private func initializeDatabase() throws {
        let dataDir = AppPaths.dataDirectory
        try? FileManager.default.createDirectory(at: dataDir, withIntermediateDirectories: true)

        try database.initialize()
    }

    private func observeWorkingPath() {
        withObservationTracking {
            _ = settings.currentWorkingPath
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.observeWorkingPath()
                self?.scheduleWorkspaceSwitch()
            }
        }
    }

    private func scheduleWorkspaceSwitch() {
        workspaceSwitchTask?.cancel()
        workspaceSwitchTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(100))
                guard let self, !Task.isCancelled else { return }
                let workingPath = settings.currentWorkingPath
                guard workingPath != activeWorkingPath || workspaceResourceWatcher == nil else { return }

                let previousDirectory = workspaceResourceWatcher?.profilesDirectory
                workspaceResourceWatcher = nil
                let cache = DIContainer.shared.core.directoryHashCache
                if let previousDirectory {
                    await cache.removeEntries(under: previousDirectory)
                }
                await cache.removeEntries(under: AppPaths.profileRootDirectory(for: workingPath))
                try Task.checkCancellation()
                try await loadWorkspace(at: workingPath)
            } catch is CancellationError {
                return
            } catch {
                DIContainer.shared.core.errorHandler.handle(error)
            }
        }
    }

    /// Loads initial data if it has not already been loaded.
    func loadInitialDataIfNeeded() async {
        if hasLoadedInitialData {
            return
        }
        if let initialLoadTask {
            await initialLoadTask.value
            return
        }

        let task = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try initializeDatabase()
                try await loadWorkspace(at: settings.currentWorkingPath)
                await refreshWorkingPathOptions()
                hasLoadedInitialData = true
            } catch {
                DIContainer.shared.core.errorHandler.handle(error)
                gamesByWorkingPath = [:]
            }
        }

        initialLoadTask = task
        await task.value
        initialLoadTask = nil
    }

    func addGame(_ game: GameVersionInfo) async throws {
        try await persistGame(game, refreshWorkingPathOptions: true, action: "added")
    }

    func deleteGame(id: String) async throws {
        let workingPath = settings.currentWorkingPath
        guard let game = getGame(by: id) else {
            throw GlobalError.validation(
                i18nKey: "error.validation.game_not_found_delete",
                level: .notification,
                message: "Game not found for deletion: id=\(id) in workingPath=\(workingPath)",
            )
        }
        try await Task.detached(priority: .userInitiated) {
            try self.database.deleteGame(id: id)
        }.value

        gamesByWorkingPath[workingPath]?.removeAll { $0.id == id }
        await refreshWorkingPathOptions()

        AppLog.game.info("Successfully deleted game: \(game.gameName) (working path: \(workingPath))")
    }

    /// Deletes all games with the specified name in the current working path.
    ///
    /// - Parameter gameName: The name of the games to delete.
    func deleteGamesByName(_ gameName: String) async throws {
        let workingPath = settings.currentWorkingPath
        try await Task.detached(priority: .userInitiated) {
            try self.database.deleteGames(workingPath: workingPath, gameName: gameName)
        }.value

        gamesByWorkingPath[workingPath]?.removeAll { $0.gameName == gameName }
        corruptedGamesByWorkingPath[workingPath]?.removeAll { $0 == gameName }
        await refreshWorkingPathOptions()

        AppLog.game.info("Successfully deleted game record named \(gameName) (working path: \(workingPath))")
    }

    /// Renames a game by updating its profile directory and database record.
    func renameGame(id: String, to newName: String) async throws {
        guard var game = getGame(by: id) else {
            throw GlobalError.validation(
                i18nKey: "error.validation.game_not_found_status",
                level: .notification,
                message: "Game not found for rename: id=\(id)",
            )
        }

        let oldName = game.gameName
        guard oldName != newName else { return }

        let oldDir = AppPaths.profileDirectory(gameName: oldName)
        let newDir = AppPaths.profileDirectory(gameName: newName)

        guard !FileManager.default.fileExists(atPath: newDir.path) else {
            throw GlobalError.validation(
                i18nKey: "error.validation.game_name_already_exists",
                level: .notification,
                message: "A game with the name '\(newName)' already exists",
            )
        }

        try await Task.detached(priority: .userInitiated) {
            try FileManager.default.moveItem(at: oldDir, to: newDir)
        }.value

        game.gameName = newName
        try await updateGame(game)
        AppLog.game.info("Successfully renamed game from '\(oldName)' to '\(newName)'")
    }

    func getGame(by id: String) -> GameVersionInfo? {
        games.first { $0.id == id }
    }

    /// Watches every profile in the supplied workspace so global installation can reuse hash snapshots.
    func watchProfiles(at profilesDirectory: URL?) async {
        workspaceResourceWatcher = profilesDirectory.flatMap(ModsDirectoryTreeWatcher.init(profilesDirectory:))
        await DIContainer.shared.core.directoryHashCache.setWatchedRootKey(
            workspaceResourceWatcher?.profilesDirectoryKey,
        )
    }

    /// Scopes notification delivery to the game currently shown in the sidebar.
    func setNotificationProfile(_ profile: URL?) async {
        let key = profile.map(ModScanner.directoryKey(for:))
        await DIContainer.shared.core.directoryHashCache.setNotificationProfileKey(key)
    }

    func updateGame(_ game: GameVersionInfo) async throws {
        try await persistGame(game, refreshWorkingPathOptions: false, action: "updated")
    }

    /// Persists `game` and updates the in-memory cache.
    private func persistGame(
        _ game: GameVersionInfo,
        refreshWorkingPathOptions shouldRefreshWorkingPathOptions: Bool,
        action: String,
    ) async throws {
        let workingPath = settings.currentWorkingPath

        try await Task.detached(priority: .userInitiated) {
            try self.database.saveGame(game, workingPath: workingPath)
        }.value

        upsertGameInMemory(game, workingPath: workingPath)
        if shouldRefreshWorkingPathOptions {
            await refreshWorkingPathOptions()
        }

        AppLog.game.info("Successfully \(action) game: \(game.gameName) (working path: \(workingPath))")
    }

    private func upsertGameInMemory(_ game: GameVersionInfo, workingPath: String) {
        var games = gamesByWorkingPath[workingPath] ?? []
        games.removeAll { $0.id != game.id && $0.gameName == game.gameName }

        if let index = games.firstIndex(where: { $0.id == game.id }) {
            games[index] = game
        } else {
            games.append(game)
        }

        gamesByWorkingPath[workingPath] = games
        corruptedGamesByWorkingPath[workingPath]?.removeAll { $0 == game.gameName }
    }

    /// Reloads all working paths and their game counts.
    func refreshWorkingPathOptions() async {
        var options = (try? await Task.detached(priority: .userInitiated) {
            try self.database.loadWorkingPathsWithCounts()
        }.value) ?? []
        guard !Task.isCancelled else { return }
        let currentPath = settings.currentWorkingPath
        if !options.contains(where: { $0.path == currentPath }) {
            options.append((currentPath, 0))
        }
        workingPathOptions = options.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }

    private func loadWorkspace(at workingPath: String) async throws {
        let profileRootDir = AppPaths.profileRootDirectory(for: workingPath)
        await watchProfiles(at: profileRootDir)
        activeWorkingPath = workingPath

        let (validGames, corruptedNames) = try await Task.detached(priority: .userInitiated) {
            let games = try self.database.loadGames(workingPath: workingPath)
            let fm = FileManager.default
            let localGameNames: Set<String>
            do {
                if fm.fileExists(atPath: profileRootDir.path) {
                    let contents = try fm.contentsOfDirectory(atPath: profileRootDir.path)
                    let filtered = contents.filter { !$0.hasPrefix(".") }
                    localGameNames = Set(filtered)
                } else {
                    localGameNames = []
                }
            } catch {
                AppLog.game.error("Unable to read game directory at working path: \(workingPath), error: \(error.localizedDescription)")
                localGameNames = []
            }
            let valid = games.filter { localGameNames.contains($0.gameName) }
            let dbGameNames = Set(games.map(\.gameName))
            return (valid, dbGameNames.symmetricDifference(localGameNames).sorted())
        }.value

        guard workingPath == activeWorkingPath else { return }
        gamesByWorkingPath[workingPath] = validGames
        corruptedGamesByWorkingPath[workingPath] = corruptedNames

        AppLog.game.info("Successfully loaded \(validGames.count) games (working path: \(workingPath))")
    }
}
