//
//  BatchResourceInstallViewModel.swift
//  ResourceFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import Observation

/// Installation state of one selected project in a batch.
enum BatchInstallItemState: Equatable {
    case pending
    case ready
    case installing
    case success
    case failed
    case skipped(BatchInstallSkipReason)
}

/// Why a selected project cannot be installed in the current batch.
enum BatchInstallSkipReason: Equatable {
    case noCompatibleVersion
    case dependencyUnavailable
    case loadFailed

    /// User-facing reason text.
    var localizedText: String {
        switch self {
        case .noCompatibleVersion:
            return "global_resource.no_version_available".localized()
        case .dependencyUnavailable:
            return "resource.batch_install.dependency_unavailable".localized()
        case .loadFailed:
            return "resource.batch_install.load_failed".localized()
        }
    }
}

/// Installation status of one selected project once install starts.
enum BatchInstallStatus: Equatable {
    case installing
    case success
    case failure
}

/// Loading state of a selected project's detail.
enum BatchDetailLoadState {
    case loading
    case loaded(ModrinthProjectDetail)
    case failed
}

/// Receives the success callback from the shared single-resource install view model.
private final class BatchInstallResultBox {
    var succeeded = false
}

/// One selected project, backed by the shared single-resource install view model.
@MainActor
@Observable
final class BatchInstallItem: Identifiable {
    nonisolated var id: String { project.projectId }
    let project: ModrinthProject
    let installViewModel: ResourceInstallViewModel
    var detailState: BatchDetailLoadState = .loading
    var installStatus: BatchInstallStatus?

    @ObservationIgnored private let resultBox: BatchInstallResultBox

    init(
        project: ModrinthProject,
        detail: ModrinthProjectDetail?,
        game: GameVersionInfo,
        downloadLimiter: AsyncSemaphore,
    ) {
        let box = BatchInstallResultBox()
        resultBox = box
        self.project = project
        detailState = detail.map { .loaded($0) } ?? .failed
        let configuration = ResourceInstallViewModel.Configuration(
            dismissOnFailure: true,
            reportsInstallErrors: false,
            downloadLimiter: downloadLimiter,
        ) { _, _ in
            box.succeeded = true
        }
        installViewModel = ResourceInstallViewModel(
            project: project,
            resourceType: ResourceType.mod.rawValue,
            fixedGame: game,
            configuration: configuration,
        )
        installViewModel.isLoadingVersions = true
    }

    /// Loaded project detail, or nil while loading or after a failure.
    var detail: ModrinthProjectDetail? {
        guard case let .loaded(detail) = detailState else { return nil }
        return detail
    }

    /// Whether the shared install view model reported success.
    var succeeded: Bool {
        resultBox.succeeded
    }

    /// Current state derived from the shared install view model and install status.
    var state: BatchInstallItemState {
        if let installStatus {
            switch installStatus {
            case .installing:
                return .installing
            case .success:
                return .success
            case .failure:
                return .failed
            }
        }
        switch detailState {
        case .loading:
            return .pending
        case .failed:
            return .skipped(.loadFailed)
        case .loaded:
            break
        }
        let viewModel = installViewModel
        if viewModel.isLoadingVersions || viewModel.dependencyState.isLoading {
            return .pending
        }
        guard viewModel.selectedVersion != nil else {
            return .skipped(.noCompatibleVersion)
        }
        if hasUnavailableDependency {
            return .skipped(.dependencyUnavailable)
        }
        return .ready
    }

    private var hasUnavailableDependency: Bool {
        let state = installViewModel.dependencyState
        return state.dependencies.contains { state.versions[$0.id]?.first == nil }
    }
}

/// Coordinates batch installation by composing the shared single-resource install view model
/// for each selected project.
@MainActor
@Observable
final class BatchResourceInstallViewModel {
    enum Phase: Equatable {
        case planning
        case ready
        case installing
        case finished
    }

    let game: GameVersionInfo
    let items: [BatchInstallItem]

    private(set) var phase: Phase = .planning

    @ObservationIgnored private var didPrepare = false
    @ObservationIgnored private var didReportFailures = false

    init(
        projects: [ModrinthProject],
        details: [String: ModrinthProjectDetail],
        game: GameVersionInfo,
    ) {
        self.game = game
        let downloadLimiter = AsyncSemaphore(
            value: max(DIContainer.shared.ui.gameSettingsManager.concurrentDownloads, 1),
        )
        let items = projects.map { project in
            BatchInstallItem(
                project: project,
                detail: details[project.projectId],
                game: game,
                downloadLimiter: downloadLimiter,
            )
        }
        self.items = items
        for item in items {
            item.installViewModel.onDependencyStateChange = { [weak self, weak item] in
                guard let self, let item else { return }
                synchronizeDependencies(triggeredBy: item)
            }
        }
    }

    /// Whether any item is still resolving details, versions, or dependencies.
    var isPreparingItems: Bool {
        items.contains { $0.state == .pending }
    }

    /// Whether the sheet can start installing the ready items.
    var canInstall: Bool {
        phase == .ready && !isPreparingItems && items.contains { $0.state == .ready }
    }

    /// Whether the shared install button should show a loading indicator.
    var isInstallLoading: Bool {
        phase == .planning || phase == .installing || isPreparingItems
    }

    /// Loads project details and compatible versions, then lets each item's install view model
    /// resolve its dependencies.
    func prepare() async {
        guard !didPrepare else { return }
        didPrepare = true
        defer {
            if phase == .planning {
                didPrepare = false
            }
        }

        if let first = items.first {
            let hashes = await first.installViewModel.installedModHashes(for: game)
            guard !Task.isCancelled else { return }
            for item in items {
                item.installViewModel.cacheInstalledModHashes(hashes, for: game)
            }
        }

        await resolveProjects()
        guard !Task.isCancelled else { return }
        await loadDependencies()
        guard !Task.isCancelled else { return }
        phase = .ready
    }

    /// Starts installing every ready project through its shared install view model.
    func startInstall() {
        guard canInstall else { return }
        let activeItems = items.filter { $0.state == .ready }
        deduplicateDependencies(for: activeItems)

        for item in activeItems {
            item.installStatus = .installing
        }
        phase = .installing

        for item in activeItems {
            item.installViewModel.installModWithDependencies { [weak self] in
                self?.finishInstall(for: item)
            }
        }
    }

    /// Cancels any remaining work when the sheet is dismissed.
    func cleanup() {
        for item in items {
            item.installViewModel.cleanup()
        }
    }

    /// Reports failed projects in a single popup after the sheet closes, showing only their names.
    func reportFailures() {
        guard phase == .finished, !didReportFailures else { return }
        let titles = items
            .filter { $0.installStatus == .failure }
            .map(\.project.title)
        guard !titles.isEmpty else { return }
        didReportFailures = true
        DIContainer.shared.core.errorHandler.handle(
            GlobalError.installation(
                i18nKey: titles.joined(separator: "\n"),
                level: .popup,
            ),
        )
    }

    /// Keeps only the first owner of each dependency so shared dependencies download once.
    private func deduplicateDependencies(for activeItems: [BatchInstallItem]) {
        var claimed = Set(activeItems.map { $0.project.projectId })
        for item in activeItems {
            let state = item.installViewModel.dependencyState
            let dependencies = state.dependencies.filter { claimed.insert($0.id).inserted }
            guard dependencies.count != state.dependencies.count else { continue }
            let keptIDs = Set(dependencies.map(\.id))
            var updated = state
            updated.dependencies = dependencies
            updated.versions = state.versions.filter { keptIDs.contains($0.key) }
            updated.selected = state.selected.filter { keptIDs.contains($0.key) }
            item.installViewModel.dependencyState = updated
        }
    }

    private func finishInstall(for item: BatchInstallItem) {
        guard item.installStatus == .installing else { return }
        item.installStatus = item.succeeded ? .success : .failure
        if !item.succeeded {
            AppLog.resource.error("Batch install failed for \(item.project.title)")
        }
        if items.allSatisfy({ $0.installStatus != .installing }) {
            phase = .finished
        }
    }

    private func resolveProjects() async {
        await runConcurrently(items) { item in
            await item.installViewModel.loadVersions(for: self.game, loadDependencies: false)
        }
    }

    /// Loads project details for the selected projects before the sheet is presented.
    nonisolated static func loadDetails(for projects: [ModrinthProject]) async -> [String: ModrinthProjectDetail] {
        let semaphore = AsyncSemaphore(value: 4)
        return await withTaskGroup(of: (String, ModrinthProjectDetail?).self) { group in
            for project in projects {
                group.addTask {
                    await semaphore.wait()
                    let detail = await fetchProjectDetail(projectId: project.projectId)
                    await semaphore.signal()
                    return (project.projectId, detail)
                }
            }
            var details: [String: ModrinthProjectDetail] = [:]
            for await (projectId, detail) in group {
                if let detail {
                    details[projectId] = detail
                }
            }
            return details
        }
    }

    nonisolated private static func fetchProjectDetail(projectId: String) async -> ModrinthProjectDetail? {
        do {
            let detail = try await ModrinthService.fetchProjectDetailsThrowing(id: projectId)
            try Task.checkCancellation()
            return detail
        } catch {
            if !(error is CancellationError) {
                let globalError = GlobalError.from(error)
                AppLog.resource.error("Failed to prepare batch install for \(projectId): \(globalError.localizedDescription)")
                DIContainer.shared.core.errorHandler.handle(globalError)
            }
            return nil
        }
    }

    private func loadDependencies() async {
        await runConcurrently(items) { item in
            guard let version = item.installViewModel.selectedVersion else { return }
            await item.installViewModel.loadDependenciesAndWait(for: version, game: self.game)
        }
    }

    /// Runs `operation` for each item with at most four concurrent operations.
    private func runConcurrently(
        _ items: [BatchInstallItem],
        operation: @escaping @MainActor @Sendable (BatchInstallItem) async -> Void,
    ) async {
        let semaphore = AsyncSemaphore(value: 4)
        await withTaskGroup(of: Void.self) { group in
            for item in items {
                group.addTask { [self] in
                    await semaphore.wait()
                    await operation(item)
                    await semaphore.signal()
                }
            }
            await group.waitForAll()
        }
    }

    private func synchronizeDependencies(triggeredBy item: BatchInstallItem) {
        let state = item.installViewModel.dependencyState
        for dependency in state.dependencies {
            guard let version = state.selected[dependency.id].flatMap(\.self) else { continue }
            for other in items where other !== item {
                let otherState = other.installViewModel.dependencyState
                guard otherState.versions[dependency.id]?.contains(where: { $0.id == version.id }) == true,
                      (otherState.selected[dependency.id].flatMap(\.self))?.id != version.id
                else { continue }
                other.installViewModel.dependencyState.selected[dependency.id] = version
            }
        }
    }
}
