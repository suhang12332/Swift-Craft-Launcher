//
//  SkinToolDetailViewModel+Cape.swift
//  PlayerFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import SwiftUI

extension SkinToolDetailViewModel {
    /// Loads the currently active cape image if one exists and no manual selection has been made.
    func loadCurrentActiveCapeIfNeeded(
        from profile: MinecraftProfileResponse,
        resolvedPlayer: Player?,
    ) async {
        do {
            try Task.checkCancellation()

            if let manualSelectedId = selectedCapeId,
               let activeId = PlayerSkinService.getActiveCapeId(from: profile),
               manualSelectedId != activeId {
                return
            }

            if let capeURL = publicSkinInfo?.capeURL, !capeURL.isEmpty {
                selectedCapeImageURL = capeURL
                await downloadCapeTextureAndSetImage(from: capeURL, resolvedPlayer: resolvedPlayer)
                try Task.checkCancellation()
                return
            }

            guard let activeCapeId = PlayerSkinService.getActiveCapeId(from: profile) else {
                selectedCapeImageURL = nil
                selectedCapeLocalPath = nil
                selectedCapeImage = nil
                return
            }

            guard let capes = profile.capes, !capes.isEmpty else {
                selectedCapeImageURL = nil
                selectedCapeLocalPath = nil
                selectedCapeImage = nil
                return
            }

            guard let activeCape = capes.first(where: { $0.id == activeCapeId && $0.state == "ACTIVE" }) else {
                selectedCapeImageURL = nil
                selectedCapeLocalPath = nil
                selectedCapeImage = nil
                return
            }

            selectedCapeImageURL = activeCape.url
            await downloadCapeTextureAndSetImage(from: activeCape.url, resolvedPlayer: resolvedPlayer)
            try Task.checkCancellation()
        } catch is CancellationError {
            // Cancellation is expected when the view disappears.
        } catch {
            AppLog.player.error("Failed to load current active cape: \(error)")
        }
    }

    /// Downloads a cape texture and sets the image for display.
    func downloadCapeTextureAndSetImage(
        from urlString: String,
        resolvedPlayer: Player?,
    ) async {
        if let currentURL = selectedCapeImageURL,
           currentURL == urlString,
           let currentPath = selectedCapeLocalPath,
           let cachedCGImage = await Self.decodeCGImage(at: URL(fileURLWithPath: currentPath)) {
            try? Task.checkCancellation()
            selectedCapeImage = NSImage(cgImage: cachedCGImage, size: .zero)
            return
        }

        guard let url = URL(string: urlString.httpToHttps()) else {
            selectedCapeImage = nil
            return
        }

        do {
            let p = await playerWithCredentialIfNeeded(resolvedPlayer)
            var headers: [String: String]?
            if let t = p?.authAccessToken, !t.isEmpty {
                headers = [APIClient.Header.authorization: APIClient.bearer(t)]
            } else {
                headers = nil
            }
            let data = try await APIClient.get(url: url, headers: headers)
            try Task.checkCancellation()

            guard !data.isEmpty, let cgImage = await Self.decodeCGImage(from: data) else {
                selectedCapeImage = nil
                return
            }
            let image = NSImage(cgImage: cgImage, size: .zero)

            try Task.checkCancellation()

            if selectedCapeImageURL == urlString {
                selectedCapeImage = image
            }

            try Task.checkCancellation()

            let temporaryURL = try await Self.saveTempCapeFile(data)
            if selectedCapeImageURL == urlString {
                selectedCapeLocalPath = temporaryURL.path
            }
        } catch is CancellationError {
            // Cancellation is expected when the view disappears.
        } catch {
            AppLog.player.error("Cape download error: \(error.localizedDescription)")
        }
    }

    /// Saves cape data to a temporary file off the main actor.
    nonisolated static func saveTempCapeFile(_ data: Data) async throws -> URL {
        let temporary = try TemporaryFile(
            purpose: .playerCape,
            fileName: "cape_\(UUID().uuidString).png",
        )
        do {
            try temporary.write(data)
            try Task.checkCancellation()
            return temporary.url
        } catch is CancellationError {
            temporary.remove()
            throw CancellationError()
        }
    }
}
