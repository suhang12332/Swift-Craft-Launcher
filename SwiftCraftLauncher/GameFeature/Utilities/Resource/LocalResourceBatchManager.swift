//
//  LocalResourceBatchManager.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Performs delete operations for several local resources at once.
@MainActor
enum LocalResourceBatchManager {
    /// Deletes the selected resource files.
    static func delete(
        projects: [ModrinthProject],
        gameName: String,
        query: String,
    ) async {
        guard AppConstants.validResourceTypes.contains(query.lowercased()),
              let resourceDir = AppPaths.resourceDirectory(for: query, gameName: gameName) else {
            reportDeleteFailure(
                "Cannot delete resources: query=\(query), gameName=\(gameName) has no resource directory",
            )
            return
        }

        var didChange = false
        for project in projects {
            guard let fileName = project.fileName, !fileName.isEmpty else { continue }
            let fileURL = resourceDir.appendingPathComponent(fileName)
            guard FileManager.default.fileExists(atPath: fileURL.path) else {
                AppLog.game.warning("Skipped deleting missing local resource: \(fileURL.path)")
                continue
            }
            do {
                try FileManager.default.removeItem(at: fileURL)
                didChange = true
            } catch {
                let globalError = GlobalError.fileSystem(
                    i18nKey: "error.filesystem.file_deletion_failed",
                    level: .notification,
                    message: "Failed to remove item at \(fileURL.path): \(error.localizedDescription)",
                )
                AppLog.game.error("Failed to delete local resource \(fileName): \(globalError.localizedDescription)")
                DIContainer.shared.core.errorHandler.handle(globalError)
            }
        }
        if didChange {
            ModScanner.DirectoryHashCache.notifyLocalResourceChanged(in: resourceDir)
        }
    }

    private static func reportDeleteFailure(_ message: String) {
        let globalError = GlobalError.configuration(
            i18nKey: "error.configuration.delete_file_failed",
            level: .notification,
            message: message,
        )
        AppLog.game.error("Failed to delete local resources: \(globalError.localizedDescription)")
        DIContainer.shared.core.errorHandler.handle(globalError)
    }
}
