//
//  ModScanner+Installation.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Mod installation status checking by file hash lookup.
extension ModScanner {
    /// Determines whether a resource is installed in the given directory based on its hash.
    /// - Parameters:
    ///   - hash: The SHA-1 hash of the resource file.
    ///   - dir: The local directory containing the resource (for example, a resourcepack, shader, or datapack directory).
    /// - Returns: `true` if the resource is installed, based on the directory hash cache.
    func isResourceInstalledByHash(
        _ hash: String,
        in dir: URL,
    ) async -> Bool {
        do {
            let hashes = try await scanAllDetailIdsThrowing(in: dir)
            return hashes.contains(hash)
        } catch {
            let globalError = GlobalError.from(error)
            AppLog.game.error("Failed to check resource installation status: \(globalError.localizedDescription)")
            DIContainer.shared.core.errorHandler.handle(globalError)
            return false
        }
    }

    /// Checks whether the mod with the given hash is installed in `modsDir`.
    ///
    /// Uses the same directory-scoped hash cache as every other resource type,
    /// falling back to a scan when the directory has not been cached yet.
    func isModInstalled(
        hash: String,
        in modsDir: URL,
    ) async -> Bool {
        await isResourceInstalledByHash(hash, in: modsDir)
    }
}
