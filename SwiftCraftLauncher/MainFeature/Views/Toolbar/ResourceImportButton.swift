//
//  ResourceImportButton.swift
//  MainFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

// Toolbar button that presents a file importer for local resource installation.
//
// Supports importing `.jar` and `.zip` files for mods, datapacks, and resource packs.

import SwiftUI
import UniformTypeIdentifiers

struct ResourceImportButton: View {
    @Environment(DIContainer.self)
    private var container
    let game: GameVersionInfo
    let gameResourcesType: String

    @State private var showImporter = false
    @State private var showAddServerSheet = false

    init(
        game: GameVersionInfo,
        gameResourcesType: String,
    ) {
        self.game = game
        self.gameResourcesType = gameResourcesType
    }

    private var isServer: Bool {
        gameResourcesType.lowercased() == ResourceType.minecraftJavaServer.rawValue
    }

    private var resourceType: LocalResourceInstaller.LocalResourceType {
        switch gameResourcesType.lowercased() {
        case "datapack": .datapack
        case "resourcepack": .resourcepack
        default: .mod
        }
    }

    var body: some View {
        if isServer {
            ToolbarButton {
                showAddServerSheet = true
            } label: {
                Label("saveinfo.server.add".localized(), systemImage: "document.badge.plus")
            }
            .help("saveinfo.server.add".localized())
            .sheet(isPresented: $showAddServerSheet) {
                ServerAddressEditView(gameName: game.gameName)
            }
        } else {
            ToolbarButton {
                showImporter = true
            } label: {
                Label("common.import".localized(), systemImage: "document.badge.plus")
            }
            .help("common.import".localized())
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: resourceType.allowedExtensions.compactMap {
                    UTType(filenameExtension: $0)
                },
                allowsMultipleSelection: true,
            ) { result in
                switch result {
                case let .success(urls):
                    guard !urls.isEmpty else { return }
                    importSelectedFiles(urls)
                case let .failure(error):
                    container.core.errorHandler.handle(GlobalError.fileSystem(
                        i18nKey: "error.filesystem.file_selection_failed",
                        level: .notification,
                        message: "File picker failed: \(error.localizedDescription)",
                    ))
                }
            }
        }
    }

    /// Imports the selected files into the appropriate game resource directory.
    private func importSelectedFiles(_ urls: [URL]) {
        let queryLowercased = gameResourcesType.lowercased()

        if queryLowercased == ResourceType.modpack.rawValue
            || !AppConstants.validResourceTypes.contains(queryLowercased) {
            container.core.errorHandler.handle(GlobalError.configuration(
                i18nKey: "error.configuration.resource_directory_not_found",
                level: .notification,
                message: "Resource type '\(gameResourcesType)' is modpack or not in validResourceTypes",
            ))
            return
        }

        guard let gameRoot = AppPaths.resourceDirectory(for: gameResourcesType, gameName: game.gameName) else {
            container.core.errorHandler.handle(GlobalError.fileSystem(
                i18nKey: "error.filesystem.game_directory_not_found",
                level: .notification,
                message: "Game root not found for type=\(gameResourcesType), game=\(game.gameName)",
            ))
            return
        }

        let allowedExtensions = resourceType.allowedExtensions
        var importedCount = 0

        for fileURL in urls {
            do {
                guard let ext = fileURL.pathExtension.lowercased() as String?,
                      allowedExtensions.contains(ext)
                else {
                    throw GlobalError.resource(
                        i18nKey: "error.resource.invalid_file_type",
                        level: .notification,
                        message: "File '\(fileURL.lastPathComponent)' has unsupported extension '\(fileURL.pathExtension)'",
                    )
                }

                try LocalResourceInstaller.install(
                    fileURL: fileURL,
                    resourceType: resourceType,
                    gameRoot: gameRoot,
                )
                importedCount += 1
            } catch {
                container.core.errorHandler.handle(error)
            }
        }
    }
}
