//
//  CommonService.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Provides shared utilities for mod loader version management and classpath generation.
enum CommonService {
    static func compatibleVersionsThrowing(
        for loader: String,
        includeSnapshots: Bool = false,
    ) async throws -> [String] {
        if let gameLoader = GameLoader(rawValue: loader.lowercased()),
           gameLoader != .vanilla {
            let loaderVersions = try await fetchAllVersionThrowing(
                type: gameLoader.modrinthLoaderId,
            )
            let sortResult = CommonUtil.sortMinecraftVersions(loaderVersions.map(\.id))
            return CommonUtil.versionsAtLeast(sortResult)
        }

        let gameVersions = try await ModrinthService.fetchGameVersionsThrowing(
            includeSnapshots: includeSnapshots,
        )
        return CommonUtil.versionsAtLeast(gameVersions.map(\.version))
    }

    static func generateClasspath(
        from loader: ModrinthLoader,
        librariesDir: URL,
    ) -> String {
        let jarPaths: [String] = loader.libraries.compactMap { lib in
            guard lib.includeInClasspath else { return nil }
            if let artifactPath = lib.downloads?.artifact.path {
                return librariesDir.appendingPathComponent(artifactPath).path
            }
            guard let relativePath = mavenCoordinateToRelativePath(lib.name) else { return nil }
            return librariesDir.appendingPathComponent(relativePath).path
        }
        return jarPaths.joined(separator: ":")
    }

    static func fetchAllLoaderVersionsThrowing(
        type: String,
        minecraftVersion: String,
    ) async throws -> LoaderVersion {
        let manifest = try await fetchAllVersionThrowing(type: type)

        let filteredVersions = manifest.filter { $0.id == minecraftVersion }

        guard let firstVersion = filteredVersions.first else {
            throw GlobalError.resource(
                i18nKey: "error.resource.loader_version_not_found",
                level: .notification,
                message: "loader version '\(minecraftVersion)' not found in type '\(type)'",
            )
        }

        return firstVersion
    }

    static func fetchAllVersionThrowing(
        type: String,
    ) async throws -> [LoaderVersion] {
        let manifestURL = URLConfig.API.Modrinth.loaderManifest(loader: type)
        let manifestData = try await APIClient.get(url: manifestURL)

        do {
            let result = try JSONDecoder().decode(
                ModrinthLoaderVersion.self,
                from: manifestData,
            )

            return resolveLoaderVersions(from: result, type: type)
        } catch {
            throw GlobalError.validation(
                i18nKey: "error.validation.version_manifest_parse_failed",
                level: .notification,
                message: "failed to parse version manifest for type '\(type)', error: \(error.localizedDescription)",
            )
        }
    }

    /// Resolves the loader list attached to each game version in a launcher-meta manifest.
    ///
    /// The manifest formats differ per loader:
    /// - Fabric publishes a single universal loader list under the
    ///   `${modrinth.gameVersion}` placeholder entry; every game version reuses it.
    ///   The placeholder itself is not a real game version and is dropped.
    /// - Quilt (v1) stores the loader list once per version group and only
    ///   references the group from each game version.
    /// - Forge and NeoForge embed the loaders directly.
    ///
    /// At the exit, Quilt and NeoForge keep only concrete release numbers while
    /// every other loader trusts the manifest's game-version stability flag.
    static func resolveLoaderVersions(
        from manifest: ModrinthLoaderVersion,
        type: String,
    ) -> [LoaderVersion] {
        let includeBeta = DIContainer.shared.ui.gameSettingsManager.includeSnapshotsForGameVersions
        let type = type.lowercased()

        // Fabric publishes the full loader list under the `${modrinth.gameVersion}`
        // placeholder entry, which is not a real selectable game version.
        let universalEntry = manifest.gameVersions.first { $0.id.contains("${") }
        let gameVersions = universalEntry.map { entry in
            manifest.gameVersions.filter { $0.id != entry.id }
        } ?? manifest.gameVersions
        // Quilt stores the loader list once per version group.
        let versionGroups = Dictionary(
            (manifest.versionGroups ?? []).map { ($0.id, $0.loaders) },
        ) { first, _ in first }

        let versions = gameVersions.map { version in
            let loaders: [LoaderInfo]
            switch type {
            case GameLoader.fabric.displayName:
                loaders = universalEntry?.loaders ?? version.loaders
            case GameLoader.quilt.rawValue:
                let groupLoaders = version.loaders.isEmpty
                    ? versionGroups[version.versionGroup ?? ""] ?? []
                    : version.loaders
                loaders = groupLoaders.filter { includeBeta || CommonUtil.isReleaseVersionNumber($0.id) }
            case GameLoader.neoforge.modrinthLoaderId:
                loaders = version.loaders.filter { includeBeta || CommonUtil.isReleaseVersionNumber($0.id) }
            default:
                loaders = version.loaders
            }

            return LoaderVersion(
                id: version.id,
                stable: version.stable,
                versionGroup: version.versionGroup,
                loaders: loaders,
            )
        }

        return type == GameLoader.neoforge.modrinthLoaderId
            ? versions.filter { CommonUtil.isReleaseVersionNumber($0.id) }
            : versions.filter(\.stable)
    }

    /// Converts a Maven coordinate into an absolute path inside the libraries directory.
    ///
    /// Invalid coordinates are returned unchanged so callers can surface the original value.
    static func convertMavenCoordinateToPath(_ coordinate: String) -> String {
        guard let relativePath = mavenCoordinateToRelativePath(coordinate) else {
            return coordinate
        }

        return AppPaths.librariesDirectory.appendingPathComponent(relativePath).path
    }

    /// Converts a Maven coordinate into a path relative to the libraries directory.
    ///
    /// Supports `group:artifact:version`, the classifier form
    /// `group:artifact:version:classifier`, the five-part
    /// `group:artifact:extension:classifier:version`, and the `@extension`
    /// suffix used by some loader profiles.
    ///
    /// - Parameter coordinate: The Maven coordinate to convert.
    /// - Returns: The relative path, or `nil` when the coordinate is malformed.
    static func mavenCoordinateToRelativePath(_ coordinate: String) -> String? {
        let parts = coordinate.components(separatedBy: ":")
        guard parts.count >= 3, parts.count <= 5 else { return nil }

        let group = parts[0].replacingOccurrences(of: ".", with: "/")
        let artifact = parts[1]

        var version: String
        var classifier: String?
        var fileExtension = AppConstants.FileExtensions.jar

        switch parts.count {
        case 3:
            version = parts[2]
        case 4:
            version = parts[2]
            classifier = parts[3]
        default:
            if !parts[2].isEmpty {
                fileExtension = parts[2]
            }
            classifier = parts[3].isEmpty ? nil : parts[3]
            version = parts[4]
        }

        if let atIndex = version.lastIndex(of: "@") {
            let extensionPart = String(version[version.index(after: atIndex)...])
            version = String(version[..<atIndex])
            if !extensionPart.isEmpty {
                fileExtension = extensionPart
            }
        }

        if let currentClassifier = classifier,
           let atIndex = currentClassifier.lastIndex(of: "@") {
            let extensionPart = String(currentClassifier[currentClassifier.index(after: atIndex)...])
            classifier = String(currentClassifier[..<atIndex])
            if !extensionPart.isEmpty {
                fileExtension = extensionPart
            }
        }

        guard !artifact.isEmpty, !version.isEmpty else { return nil }

        let classifierSuffix = classifier.map { "-\($0)" } ?? ""
        return "\(group)/\(artifact)/\(version)/\(artifact)-\(version)\(classifierSuffix).\(fileExtension)"
    }

    /// Converts a Maven coordinate into a relative path, returning the input when it is malformed.
    static func parseMavenCoordinateWithAtSymbol(
        _ coordinate: String,
    ) -> String {
        mavenCoordinateToRelativePath(coordinate) ?? coordinate
    }

    /// Converts a Maven coordinate into a relative path suitable for appending to a repository URL.
    static func mavenCoordinateToRelativePathForURL(_ coordinate: String) -> String {
        mavenCoordinateToRelativePath(coordinate) ?? coordinate
    }

    static func mavenCoordinateToURL(lib: ModrinthLoaderLibrary) -> URL {
        let relativePath = mavenCoordinateToRelativePathForURL(lib.name)
        let baseURL = lib.url ?? URLConfig.API.mavenLibraries
        return baseURL.appendingPathComponent(relativePath)
    }

    static func processGameVersionPlaceholders(
        loader: ModrinthLoader,
        gameVersion: String,
    ) -> ModrinthLoader {
        var processedLoader = loader

        processedLoader.libraries = loader.libraries.map { library in
            var processedLibrary = library

            processedLibrary.name = library.name.replacingOccurrences(
                of: "${modrinth.gameVersion}",
                with: gameVersion,
            )

            return processedLibrary
        }
        return processedLoader
    }

    /// Fetches a mod loader profile, caching the raw Modrinth JSON data.
    ///
    /// Caching the raw response (rather than the decoded object) preserves the
    /// conditional rule structure so it can be re-evaluated on every decode.
    /// - Parameters:
    ///   - loaderId: The Modrinth loader identifier (e.g. "fabric").
    ///   - loaderVersion: The specific loader version.
    ///   - namespace: The cache namespace.
    ///   - gameVersion: The Minecraft game version.
    /// - Returns: The processed `ModrinthLoader`.
    static func fetchLoaderProfile(
        loaderId: String,
        loaderVersion: String,
        namespace: String,
        gameVersion: String,
    ) async throws -> ModrinthLoader {
        if let cachedData: Data = DIContainer.shared.core.appCacheManager.get(
            namespace: namespace,
            key: "profile",
            as: Data.self,
            directory: AppPaths.loaderCache,
        ) {
            return try decodeLoaderProfile(from: cachedData, loaderVersion: loaderVersion, gameVersion: gameVersion)
        }

        let versionGroup = loaderId.lowercased() == GameLoader.quilt.rawValue
            ? try await quiltVersionGroup(for: gameVersion)
            : nil
        let url = URLConfig.API.Modrinth.loaderProfile(
            loader: loaderId,
            version: loaderVersion,
            versionGroup: versionGroup,
        )
        let data = try await APIClient.get(url: url)
        let loader = try decodeLoaderProfile(from: data, loaderVersion: loaderVersion, gameVersion: gameVersion)

        do {
            try DIContainer.shared.core.appCacheManager.set(
                namespace: namespace,
                key: "profile",
                value: data,
                directory: AppPaths.loaderCache,
            )
        } catch {
            DIContainer.shared.core.errorHandler.handle(error)
        }

        return loader
    }

    /// Resolves the Quilt version group (e.g. `v1`, `v2`) a Minecraft version belongs to.
    ///
    /// Quilt profiles live under `version-group/{group}/loader-version/{version}`,
    /// and the group mapping is published by the v1 manifest.
    private static func quiltVersionGroup(for gameVersion: String) async throws -> String {
        let manifestURL = URLConfig.API.Modrinth.loaderManifest(loader: GameLoader.quilt.rawValue)
        let manifestData = try await APIClient.get(url: manifestURL)
        let manifest = try JSONDecoder().decode(ModrinthLoaderVersion.self, from: manifestData)

        guard let versionGroup = manifest.gameVersions
            .first(where: { $0.id == gameVersion })?.versionGroup
        else {
            throw GlobalError.resource(
                i18nKey: "error.resource.loader_version_not_found",
                level: .notification,
                message: "quilt version group not found for minecraft version '\(gameVersion)'",
            )
        }
        return versionGroup
    }

    /// Decodes a `ModrinthLoader` from raw JSON and applies game-version processing.
    private static func decodeLoaderProfile(
        from data: Data,
        loaderVersion: String,
        gameVersion: String,
    ) throws -> ModrinthLoader {
        var loader = try JSONDecoder().decode(ModrinthLoader.self, from: data)
        loader = processGameVersionPlaceholders(loader: loader, gameVersion: gameVersion)
        loader.version = loaderVersion
        return loader
    }

    /// Fetches loader version identifiers for the given loader type at the given Minecraft version.
    ///
    /// All loaders use the launcher-meta manifest so version resolution stays consistent
    /// across the launcher. Returns an empty array for vanilla or unknown loaders.
    /// - Parameters:
    ///   - loader: The mod loader display name (e.g. "fabric", "forge").
    ///   - gameVersion: The Minecraft version string.
    /// - Returns: An array of loader version identifier strings.
    static func fetchLoaderVersionStrings(for loader: String, gameVersion: String) async -> [String] {
        guard let gameLoader = GameLoader(rawValue: loader.lowercased()),
              gameLoader != .vanilla
        else {
            return []
        }

        do {
            let loaderVersion = try await fetchAllLoaderVersionsThrowing(
                type: gameLoader.modrinthLoaderId,
                minecraftVersion: gameVersion,
            )
            return loaderVersion.loaders.map(\.id)
        } catch {
            AppLog.game.error("Failed to get \(loader) versions: \(error.localizedDescription)")
            return []
        }
    }
}
