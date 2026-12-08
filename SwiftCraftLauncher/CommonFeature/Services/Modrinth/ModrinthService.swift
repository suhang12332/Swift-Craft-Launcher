//
//  ModrinthService.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Provides access to the Modrinth API for Minecraft mod information and versions.
enum ModrinthService {
    static func fetchVersionInfo(from version: String) async throws -> MinecraftVersionManifest {
        if let cachedData: Data = DIContainer.shared.core.appCacheManager.get(
            namespace: version,
            key: "manifest",
            as: Data.self,
            directory: AppPaths.versionCache,
        ) {
            return try decodeVersionInfo(from: cachedData, version: version)
        }

        let data = try await fetchVersionInfoDataThrowing(from: version)
        let versionInfo = try decodeVersionInfo(from: data, version: version)

        do {
            try DIContainer.shared.core.appCacheManager.set(
                namespace: version,
                key: "manifest",
                value: data,
                directory: AppPaths.versionCache,
            )
        } catch {
            DIContainer.shared.core.errorHandler.handle(error)
        }

        return versionInfo
    }

    /// Returns a relative release time for a version.
    ///
    /// Only the immutable release date is cached; the relative text is formatted
    /// on every call so it stays current.
    static func queryVersionTime(from version: String) async -> String {
        if let date = DIContainer.shared.core.versionDatesCache.date(for: version) {
            return CommonUtil.formatRelativeTime(date)
        }

        do {
            let versionInfo = try await Self.fetchVersionInfo(from: version)
            if !versionInfo.releaseTime.isEmpty {
                DIContainer.shared.core.versionDatesCache.update(
                    version: version,
                    date: versionInfo.releaseTime,
                )
            }
            return CommonUtil.formatRelativeTime(versionInfo.releaseTime)
        } catch {
            return ""
        }
    }

    /// Fetches the raw Modrinth version manifest JSON data.
    private static func fetchVersionInfoDataThrowing(from version: String) async throws -> Data {
        let url = URLConfig.API.Modrinth.versionInfo(version: version)
        return try await APIClient.get(url: url)
    }

    /// Decodes a Minecraft version manifest from its raw JSON data.
    private static func decodeVersionInfo(from data: Data, version: String) throws -> MinecraftVersionManifest {
        do {
            let decoder = JSONDecoder()
            decoder.configureForModrinth()
            return try decoder.decode(MinecraftVersionManifest.self, from: data)
        } catch {
            throw GlobalError.validation(
                i18nKey: "error.validation.version_info_parse_failed",
                level: .notification,
                message: "Failed to parse Minecraft version manifest for version '\(version)': \(error.localizedDescription)",
            )
        }
    }

    static func filterPrimaryFiles(from files: [ModrinthVersionFile]?) -> ModrinthVersionFile? {
        files?.first { $0.primary == true }
    }

    static func fetchModrinthDetailThrowing(by hash: String) async throws -> ModrinthProjectDetail {
        let (_, detail) = try await fetchModrinthVersionAndDetailThrowing(by: hash)
        return detail
    }

    /// Fetches both the exact version matching a file hash and its project detail.
    ///
    /// The `/version_file/{hash}` endpoint already returns the version, so callers
    /// that need it can avoid downloading the project's full version list.
    static func fetchModrinthVersionAndDetailThrowing(
        by hash: String,
    ) async throws -> (version: ModrinthProjectDetailVersion, detail: ModrinthProjectDetail) {
        let url = URLConfig.API.Modrinth.versionFile(hash: hash)
        let data = try await APIClient.get(url: url)

        let decoder = JSONDecoder()
        decoder.configureForModrinth()
        let version = try decoder.decode(ModrinthProjectDetailVersion.self, from: data)

        let detail = try await Self.fetchProjectDetailsThrowing(id: version.projectId)
        return (version, detail)
    }
}
