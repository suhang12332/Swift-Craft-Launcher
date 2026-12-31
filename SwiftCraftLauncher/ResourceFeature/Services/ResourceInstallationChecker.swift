//
//  ResourceInstallationChecker.swift
//  ResourceFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Identifies a card's compatible files independently of the local installation state.
struct ResourceInstallationChecker: Hashable, Sendable {
    private let projectId: String
    private let resourceType: String
    private let versions: [String]
    private let loaders: [String]
    private let serverFileName: String?
    private let gameId: String?
    private let gameName: String?

    init(
        project: ModrinthProject,
        resourceType: String,
        selectedVersions: [String],
        selectedLoaders: [String],
        gameInfo: GameVersionInfo?,
    ) {
        projectId = project.projectId
        self.resourceType = resourceType.lowercased()
        gameId = gameInfo?.id
        gameName = gameInfo?.gameName
        versions = selectedVersions.isEmpty ? gameInfo.map { [$0.gameVersion] } ?? [] : selectedVersions
        let filters = selectedLoaders.isEmpty ? gameInfo.map { [$0.modLoader] } ?? [] : selectedLoaders
        loaders = filters.map { $0.lowercased() }
        serverFileName = self.resourceType == ResourceType.minecraftJavaServer.rawValue ? project.fileName : nil
    }

    func candidateKeys() async throws -> Set<String> {
        try await Self.candidateCache.candidateKeys(for: self)
    }

    /// Clears cached lookups; call when the resource list view disappears.
    static func clearCache() async {
        await candidateCache.removeAll()
    }

    fileprivate func loadCandidateKeys() async throws -> Set<String> {
        if resourceType == ResourceType.minecraftJavaServer.rawValue {
            guard let address = try await serverAddress() else { return [] }
            return [CommonUtil.serverMatchKey(address: address)]
        }
        let candidates = try await ModrinthService.fetchProjectVersionsFilter(
            id: projectId,
            selectedVersions: versions,
            selectedLoaders: loaders,
            type: resourceType,
        )
        return Set(candidates.compactMap { ModrinthService.filterPrimaryFiles(from: $0.files)?.hashes.sha1 })
    }

    /// Resolves the server address for a Minecraft Java server project.
    ///
    /// Uses the project's file name when available, otherwise fetches the project detail.
    private func serverAddress() async throws -> String? {
        if let fileName = serverFileName, !fileName.isEmpty {
            let address = CommonUtil.parseMinecraftJavaServerInfo(from: fileName).address
            if !address.isEmpty {
                return address
            }
        }

        let detail = try await ModrinthService.fetchProjectDetailsThrowing(id: projectId, type: resourceType)
        return MinecraftJavaServerResourceUtils.parseAddress(from: detail)
    }

    private static let candidateCache = ResourceInstallationCandidateCache()
}

/// Shares candidate key lookups between the install button and multi-select availability checks.
private actor ResourceInstallationCandidateCache {
    private struct InFlightLookup {
        let id = UUID()
        let task: Task<Result<Set<String>, Error>, Never>
    }

    private var storage: [ResourceInstallationChecker: Set<String>] = [:]
    private var inFlight: [ResourceInstallationChecker: InFlightLookup] = [:]

    func candidateKeys(for checker: ResourceInstallationChecker) async throws -> Set<String> {
        if let cached = storage[checker] {
            return cached
        }

        let lookup: InFlightLookup
        if let existing = inFlight[checker] {
            lookup = existing
        } else {
            let task = Task<Result<Set<String>, Error>, Never> {
                do {
                    return .success(try await checker.loadCandidateKeys())
                } catch {
                    return .failure(error)
                }
            }
            lookup = InFlightLookup(task: task)
            inFlight[checker] = lookup
        }

        defer {
            if inFlight[checker]?.id == lookup.id {
                inFlight[checker] = nil
            }
        }

        let keys = try await lookup.task.value.get()
        guard !Task.isCancelled else { throw CancellationError() }
        storage[checker] = keys
        return keys
    }

    func removeAll() {
        storage.removeAll()
        inFlight.removeAll()
    }
}
