//
//  GameLocalResourceViewModel.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import MinecraftServerKit
import Observation
import SwiftUI

/// View model that manages paginated loading, search, and filtering of local game resources.
@MainActor
@Observable
final class GameLocalResourceViewModel {
    private(set) var scannedResources: [ModrinthProjectDetail] = []
    private(set) var isLoadingResources = false
    private(set) var isLoadingMore = false

    private(set) var currentPage: Int = 1
    private(set) var hasMoreResults: Bool = true

    private var game: GameVersionInfo?
    private var query: String = ""
    private var localFilter: LocalResourceFilter = .all

    private var allFiles: [URL] = []

    @ObservationIgnored private var pageTask: Task<Void, Never>?
    private var currentSearchText: String = ""
    private let pageSize = 20

    init() { }

    func onDisappear() {
        pageTask?.cancel()
        pageTask = nil
        resetPagination()
        allFiles = []
    }

    func updateContext(game: GameVersionInfo, query: String, localFilter: LocalResourceFilter, searchText: String = "") {
        self.game = game
        self.query = query
        self.localFilter = localFilter
        currentSearchText = searchText
        refreshResources()
    }

    func onSearchTextChanged(_ newValue: String) {
        guard newValue != currentSearchText else { return }
        currentSearchText = newValue
        reloadFirstPage(debounced: true)
    }

    func loadNextPageIfNeeded(currentProjectId: String) {
        guard hasMoreResults, pageTask == nil else { return }
        guard let index = scannedResources.firstIndex(where: { $0.id == currentProjectId }) else { return }

        let thresholdIndex = max(scannedResources.count - 5, 0)
        if index >= thresholdIndex {
            startPage(currentPage + 1)
        }
    }

    func refreshResources() {
        allFiles = []
        reloadFirstPage()
    }

    private func reloadFirstPage(debounced: Bool = false) {
        pageTask?.cancel()
        resetPagination()
        startPage(1, debounced: debounced)
    }

    private func startPage(_ page: Int, debounced: Bool = false) {
        currentPage = page
        pageTask = Task { [weak self] in
            if debounced {
                try? await Task.sleep(for: .milliseconds(500))
            }
            guard let self, !Task.isCancelled else { return }
            await loadPage()
            guard !Task.isCancelled else { return }
            isLoadingResources = false
            isLoadingMore = false
            pageTask = nil
        }
    }

    func didToggleDisableState(from oldName: String, to newName: String) {
        if let index = allFiles.firstIndex(where: { $0.lastPathComponent == oldName }) {
            allFiles[index] = allFiles[index].deletingLastPathComponent().appendingPathComponent(newName)
        }
        if !currentSearchText.isEmpty || isLoadingResources || isLoadingMore {
            reloadFirstPage()
            return
        }
        guard let row = scannedResources.firstIndex(where: { $0.fileName == oldName }) else { return }
        if localFilter == .disabled, !ResourceEnableDisableManager.isDisabled(fileName: newName) {
            scannedResources.remove(at: row)
        } else {
            scannedResources[row].fileName = newName
        }
    }

    private func resetPagination() {
        currentPage = 1
        hasMoreResults = true
        isLoadingResources = false
        isLoadingMore = false
        scannedResources = []
    }

    private var filesToScan: [URL] {
        switch localFilter {
        case .all:
            return allFiles
        case .disabled:
            return allFiles.filter { $0.lastPathComponent.hasSuffix(".disable") }
        }
    }

    private func resourceFiles() async -> [URL] {
        guard let game else { return [] }
        guard let resourceDir = AppPaths.resourceDirectory(for: query, gameName: game.gameName) else {
            let globalError = GlobalError.configuration(
                i18nKey: "error.configuration.resource_directory_not_found",
                level: .notification,
            )
            AppLog.game.error("Failed to initialize resource directory: \(globalError.localizedDescription)")
            DIContainer.shared.core.errorHandler.handle(globalError)
            return []
        }

        do {
            async let hashes: Set<String> = DIContainer.shared.core.modScanner.installedHashes(in: resourceDir)
            let files = try await ModScanner.archiveFiles(in: resourceDir)
            _ = await hashes
            return files ?? []
        } catch {
            let globalError = GlobalError.from(error)
            AppLog.game.error("Failed to get resource file list: \(globalError.localizedDescription)")
            DIContainer.shared.core.errorHandler.handle(globalError)
            return []
        }
    }

    private func filterResourcesByTitle(_ details: [ModrinthProjectDetail], searchText: String) -> [ModrinthProjectDetail] {
        let queryLower = query.lowercased()
        let filteredByType = details.filter { detail in
            if detail.id.hasPrefix("local_") || detail.id.hasPrefix("file_") {
                return true
            }
            return detail.type?.lowercased() == queryLower
        }

        let searchLower = searchText.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !searchLower.isEmpty else { return filteredByType }
        return filteredByType.filter { detail in
            detail.title.lowercased().contains(searchLower)
                || (detail.fileName?.lowercased().contains(searchLower) ?? false)
        }
    }

    private func loadPage() async {
        if query.lowercased() == ResourceType.modpack.rawValue {
            hasMoreResults = false
            return
        }

        isLoadingResources = currentPage == 1
        isLoadingMore = currentPage > 1
        if query.lowercased() == ResourceType.minecraftJavaServer.rawValue {
            await loadServers()
            return
        }

        if currentPage == 1, allFiles.isEmpty {
            let files = await resourceFiles()
            guard !Task.isCancelled else { return }
            allFiles = files
        }
        let sourceFiles = filesToScan
        let isSearching = !currentSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        while !Task.isCancelled {
            let (details, hasMore) = await DIContainer.shared.core.modScanner.scanResourceFilesPage(
                fileURLs: sourceFiles,
                page: currentPage,
                pageSize: pageSize,
            )
            guard !Task.isCancelled else { return }
            let filtered = filterResourcesByTitle(details, searchText: currentSearchText)
            if currentPage == 1 {
                scannedResources = filtered
            } else {
                let existingIds = Set(scannedResources.map(\.id))
                scannedResources.append(contentsOf: filtered.filter { !existingIds.contains($0.id) })
            }
            hasMoreResults = hasMore
            guard isSearching, hasMore else { return }
            currentPage += 1
        }
    }

    private func loadServers() async {
        hasMoreResults = false
        guard let game else { return }
        do {
            let servers = try await DIContainer.shared.system.serverAddressService.loadServerAddresses(for: game.gameName)
            guard !Task.isCancelled else { return }
            let details = servers.map { ModrinthProjectDetail.fromServer($0, info: nil, status: .checking) }
            let search = currentSearchText.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            scannedResources = search.isEmpty ? details : details.filter { $0.title.lowercased().contains(search) }
            checkServerStatuses(servers)
        } catch {
            guard !Task.isCancelled else { return }
            scannedResources = []
        }
    }

    /// Checks connection status for all servers concurrently and updates the displayed details.
    private func checkServerStatuses(_ servers: [ServerAddress]) {
        guard !servers.isEmpty else { return }
        Task.detached(priority: .userInitiated) {
            await withTaskGroup(of: (ServerAddress, ServerConnectionStatus, MinecraftServerInfo?).self) { group in
                for server in servers {
                    group.addTask {
                        let status = await NetworkUtils.checkServerConnectionStatus(
                            address: server.address,
                            port: server.port,
                            timeout: 5.0,
                        )
                        if case let .success(info) = status {
                            return (server, status, info)
                        }
                        return (server, status, nil)
                    }
                }

                for await (server, status, serverInfo) in group {
                    await MainActor.run {
                        self.applyServerResult(server: server, status: status, info: serverInfo)
                    }
                }
            }
        }
    }

    @MainActor
    private func applyServerResult(server: ServerAddress, status: ServerConnectionStatus, info: MinecraftServerInfo?) {
        guard let index = scannedResources.firstIndex(where: { $0.id == "server_\(server.id)" }) else { return }
        scannedResources[index] = ModrinthProjectDetail.fromServer(server, info: info, status: status)
    }
}
