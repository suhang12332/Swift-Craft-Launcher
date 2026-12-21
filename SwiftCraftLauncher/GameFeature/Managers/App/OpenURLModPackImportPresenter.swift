//
//  OpenURLModPackImportPresenter.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Opens a mod pack import form when the app opens a supported file URL.
@MainActor
final class OpenURLModPackImportPresenter {
    private let importViewModel = GameFormImportViewModel()

    init() { }

    func handle(url: URL) {
        guard url.isFileURL else { return }
        let supportedExtensions = [
            AppConstants.FileExtensions.zip,
            AppConstants.FileExtensions.mrpack,
        ]
        guard supportedExtensions.contains(url.pathExtension.lowercased()) else { return }

        Task {
            guard let file = await importViewModel.prepareModPackFile(from: .success([url])) else { return }
            DIContainer.shared.ui.addGameFormPresenter.present(
                initialMode: .modPack(.local(file)),
            )
        }
    }
}
