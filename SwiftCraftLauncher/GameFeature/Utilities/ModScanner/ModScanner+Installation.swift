//
//  ModScanner+Installation.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

extension ModScanner {
    /// A failed lookup leaves no resources marked as installed.
    func installedHashes(in directory: URL, mode: DirectoryHashCache.ScanMode = .cached) async -> Set<String> {
        do {
            return try await DIContainer.shared.core.directoryHashCache.hashes(in: directory, mode: mode)
        } catch is CancellationError {
            return []
        } catch {
            let globalError = GlobalError.from(error)
            AppLog.game.error("Failed to check resource installation status: \(globalError.localizedDescription)")
            DIContainer.shared.core.errorHandler.handle(globalError)
            return []
        }
    }
}
