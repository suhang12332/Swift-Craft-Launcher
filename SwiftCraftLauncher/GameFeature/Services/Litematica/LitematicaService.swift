//
//  LitematicaService.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Reads Litematica schematic files from game directories.
final class LitematicaService {
    func loadLitematicaFiles(for gameName: String) async throws -> [LitematicaInfo] {
        let schematicsDir = AppPaths.schematicsDirectory(gameName: gameName)
        return try await Task.detached(priority: .userInitiated) {
            try loadLitematicaFilesSync(schematicsDir: schematicsDir)
        }.value
    }
}

private func loadLitematicaFilesSync(schematicsDir: URL) throws -> [LitematicaInfo] {
    guard FileManager.default.fileExists(atPath: schematicsDir.path) else { return [] }
    let contents = try FileManager.default.contentsOfDirectory(
        at: schematicsDir,
        includingPropertiesForKeys: [.isRegularFileKey, .creationDateKey],
        options: [.skipsHiddenFiles],
    )
    var litematicaFiles: [LitematicaInfo] = []
    for filePath in contents {
        guard filePath.pathExtension.lowercased() == "litematic" else { continue }
        let values = try? filePath.resourceValues(forKeys: [.isRegularFileKey, .creationDateKey])
        guard values?.isRegularFile == true else { continue }
        litematicaFiles.append(LitematicaInfo(
            name: filePath.lastPathComponent,
            path: filePath,
            createdDate: values?.creationDate,
        ))
    }
    litematicaFiles.sort { ($0.createdDate ?? .distantPast) > ($1.createdDate ?? .distantPast) }
    return litematicaFiles
}
