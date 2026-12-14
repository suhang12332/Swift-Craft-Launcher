//
//  ResourceInstallViewModel.swift
//  ResourceFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import Observation

/// Shared state and install actions for the resource install sheets.
///
/// The global resource sheet lets the user choose a game; the game install
/// sheet and the failed-resource retry window provide a fixed game. Version
/// selection, dependency loading, downloading, and cancellation are identical.
@MainActor
@Observable
final class ResourceInstallViewModel {
    /// Behaviour that differs between the entry points.
    struct Configuration {
        /// Update mode replaces a single file without loading dependencies.
        let isUpdateMode: Bool
        /// When false the footer only offers a close button.
        let hasCompatibleGames: Bool
        /// Whether a failed install should close the sheet.
        let dismissOnFailure: Bool
        /// Called after a successful install with the downloaded file name and hash.
        let onSuccess: ((String?, String?) -> Void)?

        init(
            isUpdateMode: Bool = false,
            hasCompatibleGames: Bool = true,
            dismissOnFailure: Bool = false,
            onSuccess: ((String?, String?) -> Void)? = nil,
        ) {
            self.isUpdateMode = isUpdateMode
            self.hasCompatibleGames = hasCompatibleGames
            self.dismissOnFailure = dismissOnFailure
            self.onSuccess = onSuccess
        }
    }

    let project: ModrinthProject
    let resourceType: String
    let fixedGame: GameVersionInfo?
    let configuration: Configuration

    var selectedGame: GameVersionInfo?
    var selectedVersion: ModrinthProjectDetailVersion?
    var availableVersions: [ModrinthProjectDetailVersion] = []
    var dependencyState = DependencyState()
    var isDownloadingAll = false
    /// Fractional progress (0...1) of the resource file currently downloading, or `nil` while unknown.
    var downloadProgress: Double?
    var isLoadingVersions = false
    var mainVersionId = ""

    private let installTasks = InstallTaskCoordinator()
    private var dependencyTask: Task<Void, Never>?
    @ObservationIgnored private var modHashes: [String: Set<String>]

    init(
        project: ModrinthProject,
        resourceType: String,
        fixedGame: GameVersionInfo?,
        modHashes: [String: Set<String>] = [:],
        configuration: Configuration = .init(),
    ) {
        self.project = project
        self.resourceType = resourceType
        self.fixedGame = fixedGame
        self.modHashes = modHashes
        self.configuration = configuration
        selectedGame = fixedGame
    }

    /// Whether the install replaces an existing file.
    var isUpdateMode: Bool { configuration.isUpdateMode }

    /// Whether the footer should offer an install action.
    var hasCompatibleGames: Bool { configuration.hasCompatibleGames }

    /// The game to install into, whether fixed or picked by the user.
    var resolvedGame: GameVersionInfo? { fixedGame ?? selectedGame }

    /// Whether the install button should show a loading indicator.
    ///
    /// Covers the download itself, the version list refresh after the game
    /// changes, and the dependency lookup that runs after a version is picked.
    var isInstallLoading: Bool {
        isDownloadingAll || isLoadingVersions || dependencyState.isLoading
    }

    func onVersionChanged(_ version: ModrinthProjectDetailVersion?) {
        selectedVersion = version

        guard resourceType == ResourceType.mod.rawValue,
              !isUpdateMode,
              let version,
              let game = resolvedGame else {
            cancelDependencyLoad()
            dependencyState = DependencyState()
            return
        }

        loadDependencies(for: version, game: game)
    }

    private func loadDependencies(for version: ModrinthProjectDetailVersion, game: GameVersionInfo) {
        dependencyTask?.cancel()
        dependencyState.isLoading = true

        dependencyTask = Task { [weak self] in
            guard let self else { return }
            do {
                let state = try await fetchDependencyState(version: version, game: game)
                guard !Task.isCancelled else { return }
                dependencyState = state
            } catch is CancellationError {
                dependencyState = DependencyState()
            } catch {
                dependencyState = DependencyState()
                handleError(error, context: "Failed to load dependencies")
            }
        }
    }

    private func cancelDependencyLoad() {
        dependencyTask?.cancel()
        dependencyTask = nil
    }

    func installedModHashes(for game: GameVersionInfo) async -> Set<String> {
        if let hashes = modHashes[game.id] {
            return hashes
        }
        let directory = AppPaths.modsDirectory(gameName: game.gameName)
        let hashes = await DIContainer.shared.core.modScanner.installedHashes(in: directory)
        if fixedGame == nil, !Task.isCancelled {
            modHashes[game.id] = hashes
        }
        return hashes
    }

    private func fetchDependencyState(
        version: ModrinthProjectDetailVersion,
        game: GameVersionInfo,
    ) async throws -> DependencyState {
        guard !version.projectId.isEmpty else {
            throw GlobalError.validation(
                i18nKey: "error.validation.project_id_empty",
                level: .notification,
                message: "projectId is empty when loading dependencies",
            )
        }

        let missing = await ModrinthDependencyDownloader.getMissingDependenciesWithVersions(for: version, gameInfo: game) {
            await self.installedModHashes(for: game)
        }

        var versions: [String: [ModrinthProjectDetailVersion]] = [:]
        var selected: [String: ModrinthProjectDetailVersion?] = [:]
        var dependencies: [ModrinthProjectDetail] = []

        for (detail, detailVersions) in missing {
            dependencies.append(detail)
            versions[detail.id] = detailVersions
            selected[detail.id] = detailVersions.first
        }

        return DependencyState(
            dependencies: dependencies,
            versions: versions,
            selected: selected,
            isLoading: false,
        )
    }

    /// Downloads the selected version together with its manually selected dependencies.
    func installModWithDependencies(dismiss: @escaping () -> Void) {
        guard selectedVersion != nil,
              let game = resolvedGame,
              !dependencyState.isLoading else { return }

        let input = ModrinthDependencyDownloader.ManualDownloadInput(
            dependencies: dependencyState.dependencies,
            selectedVersions: dependencyState.selected.compactMapValues { $0?.id },
            dependencyVersions: dependencyState.versions,
            mainProjectId: project.projectId,
            mainProjectVersionId: mainVersionId.isEmpty ? nil : mainVersionId,
            gameInfo: game,
            resourceType: resourceType,
        )
        let projectId = project.projectId
        // Bound here rather than passed inline: the last argument being a closure literal would
        // collide with `multiple_closures_with_trailing_closure` and `trailing_closure`.
        let dependencyProgress: @Sendable (String) -> @Sendable (Int64, Int64) -> Void = { depId in
            self.progressHandler(dependencyId: depId)
        }

        startInstall(dismiss: dismiss) {
            let success = await ModrinthDependencyDownloader.downloadManualDependenciesAndMain(
                input: input,
                onDependencyDownloadStart: { @Sendable _ in },
                onDependencyDownloadFinish: { @Sendable _, _ in },
                onMainDownloadProgress: self.progressHandler(),
                onDependencyProgress: dependencyProgress,
            )
            guard success else {
                throw GlobalError.download(
                    i18nKey: "error.download.manual_dependencies_failed",
                    level: .notification,
                    message: "downloadManualDependenciesAndMain returned false for projectId=\(projectId)",
                )
            }
            return (nil, nil)
        }
    }

    /// Downloads only the selected resource, without dependencies.
    func installSingleResource(dismiss: @escaping () -> Void) {
        guard let version = selectedVersion, let game = resolvedGame else { return }

        let projectId = project.projectId
        let resourceType = resourceType

        startInstall(dismiss: dismiss) {
            let (success, fileName, hash) = await ModrinthDependencyDownloader.downloadMainResourceOnly(
                mainProjectId: projectId,
                version: version,
                gameInfo: game,
                query: resourceType,
                onProgress: self.progressHandler(),
            )
            guard success else {
                throw GlobalError.download(
                    i18nKey: "error.download.resource_download_failed",
                    level: .notification,
                    message: "downloadMainResourceOnly returned false for projectId=\(projectId), resourceType=\(resourceType)",
                )
            }
            return (fileName, hash)
        }
    }

    /// Adds a server address resource to the selected game.
    func addServerResource(
        projectDetail: ModrinthProjectDetail?,
        dismiss: @escaping () -> Void,
    ) {
        guard let game = resolvedGame, let projectDetail else { return }

        startInstall(dismiss: dismiss) {
            try await MinecraftJavaServerResourceUtils.addServerToGameIfNeeded(
                game: game,
                detail: projectDetail,
            )
            return (nil, nil)
        }
    }

    /// Cancels an in-flight install without dismissing the sheet.
    func cancelInstall() {
        installTasks.cancel()
        isDownloadingAll = false
    }

    /// Cancels in-flight work and resets all transient state.
    func cleanup() {
        cancelInstall()
        cancelDependencyLoad()
        modHashes.removeAll()
        selectedGame = fixedGame
        selectedVersion = nil
        availableVersions = []
        dependencyState = DependencyState()
        isLoadingVersions = false
        mainVersionId = ""
    }

    private func startInstall(
        dismiss: @escaping () -> Void,
        operation: @escaping @MainActor () async throws -> (fileName: String?, hash: String?),
    ) {
        isDownloadingAll = true
        downloadProgress = nil

        installTasks.start(
            onFinish: { [weak self] in
                self?.isDownloadingAll = false
                self?.downloadProgress = nil
            },
            operation: { [weak self] in
                guard let self else { return }
                do {
                    try Task.checkCancellation()
                    let result = try await operation()
                    configuration.onSuccess?(result.fileName, result.hash)
                    dismiss()
                } catch is CancellationError {
                    return
                } catch {
                    handleError(error, context: "Resource installation failed")
                    if configuration.dismissOnFailure {
                        dismiss()
                    }
                }
            },
        )
    }

    /// 0...1 download fraction handler; a `dependencyId` writes to that dependency's row,
    /// `nil` writes to the main title. Unknown totals (`NSURLSessionTransferSizeUnknown`) are skipped.
    nonisolated private func progressHandler(dependencyId: String? = nil) -> @Sendable (Int64, Int64) -> Void {
        { [weak self] bytesWritten, totalBytes in
            guard totalBytes > 0 else { return }
            let fraction = min(max(Double(bytesWritten) / Double(totalBytes), 0), 1)
            Task { @MainActor in
                if let dependencyId {
                    self?.dependencyState.downloadProgress[dependencyId] = fraction
                } else {
                    self?.downloadProgress = fraction
                }
            }
        }
    }

    private func handleError(_ error: Error, context: String) {
        let globalError = GlobalError.from(error)
        AppLog.resource.error("\(context): \(globalError.localizedDescription)")
        DIContainer.shared.core.errorHandler.handle(globalError)
    }
}
