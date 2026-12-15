//
//  DownloadManager.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

enum DownloadManager {
    /// Downloads a resource file to the appropriate game directory.
    /// - Parameters:
    ///   - game: The game version information.
    ///   - urlString: The download URL string.
    ///   - resourceType: The resource type (e.g., "mod", "datapack", "shader", "resourcepack").
    ///   - expectedSha1: An optional expected SHA-1 hash for verification.
    ///   - progressHandler: An optional closure invoked with (bytesWritten, totalBytes) on progress updates.
    /// - Returns: The local URL of the downloaded file.
    /// - Throws: A ``GlobalError`` if the operation fails.
    static func downloadResource(
        for game: GameVersionInfo,
        urlString: String,
        resourceType: String,
        expectedSha1: String? = nil,
        progressHandler: (@Sendable (Int64, Int64) -> Void)? = nil,
    ) async throws -> URL {
        guard let url = URL(string: urlString) else {
            throw GlobalError.validation(
                i18nKey: "error.validation.invalid_download_url",
                level: .notification,
                message: "Invalid URL string: \"\(urlString)\"",
            )
        }

        guard let type = ResourceType(from: resourceType) else {
            throw GlobalError.resource(
                i18nKey: "error.resource.unknown_type",
                level: .notification,
                message: "Unknown resource type: \"\(resourceType)\" for URL: \(urlString)",
            )
        }

        let resourceDir: URL? = {
            switch type {
            case .mod:
                return AppPaths.modsDirectory(gameName: game.gameName)
            case .datapack:
                let lowercasedPath = url.lastPathComponent.lowercased()
                if lowercasedPath.hasSuffix(".\(AppConstants.FileExtensions.jar)") {
                    return AppPaths.modsDirectory(gameName: game.gameName)
                }
                return AppPaths.datapacksDirectory(gameName: game.gameName)
            case .shader:
                return AppPaths.shaderpacksDirectory(gameName: game.gameName)
            case .resourcepack:
                let lowercasedPath = url.lastPathComponent.lowercased()
                if lowercasedPath.hasSuffix(".\(AppConstants.FileExtensions.jar)") {
                    return AppPaths.modsDirectory(gameName: game.gameName)
                }
                return AppPaths.resourcepacksDirectory(gameName: game.gameName)
            case .modpack, .minecraftJavaServer:
                return nil
            }
        }()

        guard let resourceDirUnwrapped = resourceDir else {
            throw GlobalError.resource(
                i18nKey: "error.resource.directory_not_found",
                level: .notification,
                message: "No resource directory for type \(type.rawValue), game: \(game.gameName), file: \(url.lastPathComponent)",
            )
        }

        let destURL = resourceDirUnwrapped.appendingPathComponent(url.lastPathComponent)
        return try await ProgressDownloadManager.downloadFile(
            urlString: url.absoluteString,
            destinationURL: destURL,
            expectedSha1: expectedSha1,
            progressHandler: progressHandler,
        )
    }

    /// Downloads a file to a specified destination URL.
    /// - Parameters:
    ///   - urlString: The download URL string.
    ///   - destinationURL: The local file destination.
    ///   - expectedSha1: An optional expected SHA-1 hash for verification.
    ///   - headers: Optional HTTP request headers.
    ///   - progressHandler: An optional closure invoked with (bytesWritten, totalBytes) on progress updates.
    /// - Returns: The local URL of the downloaded file.
    /// - Throws: A ``GlobalError`` if the operation fails.
    static func downloadFile(
        urlString: String,
        destinationURL: URL,
        expectedSha1: String? = nil,
        headers: [String: String]? = nil,
        progressHandler: (@Sendable (Int64, Int64) -> Void)? = nil,
    ) async throws -> URL {
        try await ProgressDownloadManager.downloadFile(
            urlString: urlString,
            destinationURL: destinationURL,
            expectedSha1: expectedSha1,
            headers: headers,
            progressHandler: progressHandler,
        )
    }
}
