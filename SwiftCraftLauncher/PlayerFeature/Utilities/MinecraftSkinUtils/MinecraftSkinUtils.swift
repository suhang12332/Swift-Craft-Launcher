//
//  MinecraftSkinUtils.swift
//  PlayerFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import ImageIO
import SwiftUI

/// Renders a Minecraft player skin as a head avatar.
///
/// Supports loading from a remote URL, an asset catalog, or a local file path.
/// Rendered images are cached by source for efficient reuse.
struct MinecraftSkinUtils: View {
    let type: SkinType
    let src: String
    let size: CGFloat

    @State private var renderedCache: RenderedImageCache?
    @State private var error: String?
    @State private var isLoading: Bool = false
    @State private var loadTask: Task<Void, Never>?

    private var cacheKey: String {
        let typeString: String
        switch type {
        case .url:
            typeString = "url"
        case .asset:
            typeString = "asset"
        case .local:
            typeString = "local"
        }
        return "\(typeString):\(src)"
    }

    init(type: SkinType, src: String, size: CGFloat = 64) {
        self.type = type
        self.src = src
        self.size = size
    }

    var body: some View {
        ZStack {
            if let cache = renderedCache {
                avatarLayers(for: cache)
            } else if isLoading {
                ProgressView()
                    .controlSize(.small)
            } else if error != nil {
                SkinAvatarPlaceholder(size: size)
            }
        }
        .frame(width: size, height: size)
        .onAppear {
            if let cached = Self.getCachedRenderedImage(for: cacheKey) {
                renderedCache = cached
                isLoading = false
            } else {
                loadSkinData()
            }
        }
        .onChange(of: src) { _, _ in
            if let cached = Self.getCachedRenderedImage(for: cacheKey) {
                renderedCache = cached
                isLoading = false
                error = nil
            } else {
                renderedCache = nil
                error = nil
                loadSkinData()
            }
        }
        .onDisappear {
            loadTask?.cancel()
            loadTask = nil
        }
    }

    private func avatarLayers(for cache: RenderedImageCache) -> some View {
        ZStack {
            Image(decorative: cache.headImage, scale: 1.0)
                .interpolation(.none)
                .resizable()
                .frame(
                    width: cache.hasLayerContent ? size * 0.9 : size,
                    height: cache.hasLayerContent ? size * 0.9 : size,
                )
                .clipped()
            if cache.hasLayerContent {
                Image(decorative: cache.layerImage, scale: 1.0)
                    .interpolation(.none)
                    .resizable()
                    .frame(width: size, height: size)
                    .clipped()
            }
        }
        .shadow(color: Color.black.opacity(0.6), radius: 1)
    }

    private func loadSkinData() {
        error = nil
        isLoading = true

        loadTask?.cancel()

        loadTask = Task {
            do {
                try Task.checkCancellation()

                AppLog.player.debug("Loading skin: \(src)")

                let data = try await loadData()

                try Task.checkCancellation()

                guard let imageSource = CGImageSourceCreateWithData(data as CFData, nil),
                      let cgImage = CGImageSourceCreateImageAtIndex(imageSource, 0, nil) else {
                    throw GlobalError.validation(
                        i18nKey: "error.validation.invalid_image_data",
                        level: .silent,
                        message: "Failed to decode skin image (size: \(data.count) bytes), source: \(src)",
                    )
                }

                guard cgImage.width == 64, cgImage.height == 64 else {
                    throw GlobalError.validation(
                        i18nKey: "error.validation.unsupported_skin_format",
                        level: .silent,
                        message: "Skin dimensions are \(cgImage.width)x\(cgImage.height), expected 64x64, source: \(src)",
                    )
                }

                try Task.checkCancellation()

                let cacheKeyValue = cacheKey
                let renderedCache = await Task.detached {
                    Self.renderAndCacheImage(cgImage, for: cacheKeyValue)
                }.value

                await MainActor.run {
                    self.renderedCache = renderedCache
                    isLoading = false
                }
            } catch is CancellationError {
                await MainActor.run {
                    isLoading = false
                }
                return
            } catch let urlError as URLError where urlError.code == .cancelled {
                await MainActor.run {
                    isLoading = false
                }
                return
            } catch {
                let globalError = GlobalError.from(error)
                await MainActor.run {
                    self.error = globalError.localizedDescription
                    isLoading = false
                }
                AppLog.player.error("Skin loading failed: \(globalError.localizedDescription)")
                DIContainer.shared.core.errorHandler.handle(globalError)
            }
        }
    }
}

/// A circular placeholder shown when no skin is available.
struct SkinAvatarPlaceholder: View {
    let size: CGFloat
    var body: some View {
        Image(systemName: "person.crop.circle.badge.xmark")
            .font(.system(size: size * 0.8))
            .symbolRenderingMode(.multicolor)
            .symbolVariant(.none)
            .foregroundColor(.secondary)
    }
}
