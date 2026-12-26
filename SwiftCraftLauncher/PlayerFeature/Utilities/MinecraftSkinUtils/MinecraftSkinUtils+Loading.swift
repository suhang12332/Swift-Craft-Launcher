//
//  MinecraftSkinUtils+Loading.swift
//  PlayerFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import ImageIO

extension MinecraftSkinUtils {
    /// Loads skin data from the appropriate source based on the skin type.
    func loadData() async throws -> Data {
        switch type {
        case .asset:
            if let match = URLConfig.API.DefaultAvatars.allCases.first(where: { $0.rawValue == src }) {
                return try await APIClient.get(url: match.url)
            }
            throw GlobalError.resource(
                i18nKey: "error.resource.asset_not_found",
                level: .silent,
                message: "Default avatar not found for name: \"\(src)\"",
            )
        case .url:
            guard let url = URL(string: src) else {
                throw GlobalError.validation(
                    i18nKey: "error.network.invalid_url",
                    level: .silent,
                    message: "Invalid URL string: \"\(src)\"",
                )
            }
            return try await APIClient.get(url: url)
        case .local:
            let fileURL = URL(fileURLWithPath: src)
            return try await Task.detached(priority: .utility) {
                try Data(contentsOf: fileURL)
            }.value
        }
    }

    /// Decodes and renders skin data off the main actor.
    nonisolated static func decodeAndRenderSkin(
        _ data: Data,
        source: String,
        cacheKey: String,
    ) async throws -> RenderedImageCache? {
        guard let imageSource = CGImageSourceCreateWithData(data as CFData, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(imageSource, 0, nil) else {
            throw GlobalError.validation(
                i18nKey: "error.validation.invalid_image_data",
                level: .silent,
                message: "Failed to decode skin image (size: \(data.count) bytes), source: \(source)",
            )
        }

        guard cgImage.width == 64, cgImage.height == 64 else {
            throw GlobalError.validation(
                i18nKey: "error.validation.unsupported_skin_format",
                level: .silent,
                message: "Skin dimensions are \(cgImage.width)x\(cgImage.height), expected 64x64, source: \(source)",
            )
        }

        try Task.checkCancellation()
        return renderAndCacheImage(cgImage, for: cacheKey)
    }
}
