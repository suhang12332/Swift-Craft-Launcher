//
//  SkinToolDetailViewModel+SkinImport.swift
//  PlayerFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

extension SkinToolDetailViewModel {
    /// Loads the current skin image from the server for the 3D preview renderer.
    func loadCurrentSkinRenderImageIfNeeded(resolvedPlayer: Player?) {
        if selectedSkinImage != nil || selectedSkinPath != nil {
            return
        }
        guard let urlString = publicSkinInfo?.skinURL?.httpToHttps(),
              let url = URL(string: urlString) else { return }

        loadSkinImageTask?.cancel()
        loadSkinImageTask = Task {
            do {
                let p = await self.playerWithCredentialIfNeeded(resolvedPlayer)
                var headers: [String: String]?
                if let t = p?.authAccessToken, !t.isEmpty {
                    headers = [APIClient.Header.authorization: APIClient.bearer(t)]
                } else {
                    headers = nil
                }
                let data = try await APIClient.get(url: url, headers: headers)
                guard !data.isEmpty, let cgImage = await Self.decodeCGImage(from: data) else { return }
                try Task.checkCancellation()
                self.currentSkinRenderImage = NSImage(cgImage: cgImage, size: .zero)
            } catch is CancellationError {
            } catch {
                AppLog.player.error("Failed to load current skin image for renderer: \(error)")
            }
        }
    }

    /// Processes a dropped or pasted skin image.
    ///
    /// - Parameter image: The dropped `NSImage`.
    func handleSkinDroppedImage(_ image: NSImage) {
        nonisolated(unsafe) let sourceImage = image
        Task {
            let data = await Task.detached(priority: .userInitiated) { () -> Data? in
                guard let tiff = sourceImage.tiffRepresentation,
                      let bitmap = NSBitmapImageRep(data: tiff) else { return nil }
                return bitmap.representation(using: .png, properties: [:])
            }.value

            guard let data else {
                AppLog.player.error("Failed to convert dropped image to PNG data")
                return
            }

            guard data.isPNG else {
                AppLog.player.error("Converted data is not valid PNG format")
                return
            }

            selectedSkinData = data
            selectedSkinImage = image
            let model = currentModel.rawValue
            let path = await Task.detached(priority: .userInitiated) {
                Self.saveTempSkinFile(data: data)?.path
            }.value
            selectedSkinPath = path
            updateHasChanges()

            AppLog.player.info("Skin image dropped and processed successfully. Model: \(model)")
        }
    }

    /// Handles the result of a file importer selection.
    func handleFileSelection(_ result: Result<[URL], Error>) {
        switch result {
        case let .success(urls):
            guard let url = urls.first,
                  url.startAccessingSecurityScopedResource() else { return }

            let urlForBackground = url
            Task {
                let data = await Task.detached(priority: .userInitiated) {
                    try? Data(contentsOf: urlForBackground)
                }.value
                urlForBackground.stopAccessingSecurityScopedResource()
                if let data {
                    await self.processSkinData(data, filePath: urlForBackground.path)
                } else {
                    AppLog.player.error("Failed to read skin file")
                }
            }
        case let .failure(error):
            AppLog.player.error("File selection failed: \(error)")
        }
    }

    /// Handles a drag-and-drop operation of skin images.
    ///
    /// - Parameter providers: The item providers from the drop session.
    /// - Returns: `true` if the drop was accepted.
    func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }

        provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { [weak self] data, _ in
            guard let data else { return }
            Task { @MainActor in
                guard let self else { return }
                let tempURL = await Task.detached(priority: .userInitiated) { () -> URL? in
                    Self.saveTempSkinFile(data: data)
                }.value
                await self.processSkinData(data, filePath: tempURL?.path)
            }
        }
        return true
    }

    /// Processes raw skin data and updates the UI state.
    func processSkinData(_ data: Data, filePath: String? = nil) async {
        guard data.isPNG else { return }
        let cgImage = await Self.decodeCGImage(from: data)
        selectedSkinData = data
        selectedSkinImage = cgImage.map { NSImage(cgImage: $0, size: .zero) }
        selectedSkinPath = filePath
        updateHasChanges()
    }

    /// Decodes image data off the main actor.
    nonisolated static func decodeCGImage(from data: Data) async -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    /// Decodes an image file off the main actor.
    nonisolated static func decodeCGImage(at url: URL) async -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    /// Saves skin data to a temporary file and returns the file URL.
    nonisolated static func saveTempSkinFile(data: Data) -> URL? {
        do {
            let temporary = try TemporaryFile(
                purpose: .playerSkin,
                fileName: "temp_skin_\(UUID().uuidString).png",
            )
            try temporary.write(data)
            return temporary.url
        } catch {
            AppLog.player.error("Failed to save temporary skin file: \(error)")
            return nil
        }
    }
}
