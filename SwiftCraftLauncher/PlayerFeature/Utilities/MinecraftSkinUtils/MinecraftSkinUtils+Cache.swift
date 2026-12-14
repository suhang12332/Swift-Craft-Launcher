//
//  MinecraftSkinUtils+Cache.swift
//  PlayerFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import CoreGraphics
import Foundation
import SwiftUI

extension MinecraftSkinUtils {
    /// An in-memory cache mapping cache keys to rendered skin images.
    ///
    /// `NSCache` is thread-safe; it is declared `nonisolated(unsafe)` so the
    /// renderer can run off the main actor.
    nonisolated(unsafe) static let imageCache: NSCache<NSString, RenderedImageCache> = {
        let cache = NSCache<NSString, RenderedImageCache>()
        cache.countLimit = MinecraftSkinConstants.maxCacheSize
        cache.totalCostLimit = MinecraftSkinConstants.maxCacheMemory
        cache.name = "MinecraftSkinCache"
        return cache
    }()

    /// Returns a cached rendered image for the given key, or `nil` if none exists.
    nonisolated static func getCachedRenderedImage(for key: String) -> RenderedImageCache? {
        let nsKey = key as NSString
        return imageCache.object(forKey: nsKey)
    }

    /// A Boolean value indicating whether the image has any non-transparent pixels.
    nonisolated static func hasNonTransparentPixels(_ cgImage: CGImage) -> Bool {
        let width = cgImage.width
        let height = cgImage.height

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bytesPerPixel = 4
        let bytesPerRow = bytesPerPixel * width
        let bitsPerComponent = 8

        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: bitsPerComponent,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue,
        ),
            let pixelData = context.data?.assumingMemoryBound(to: UInt8.self) else {
            return false
        }

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        for y in 0 ..< height {
            for x in 0 ..< width {
                let pixelOffset = (y * width + x) * bytesPerPixel
                let alpha = pixelData[pixelOffset + 3]
                if alpha > 0 {
                    return true
                }
            }
        }
        return false
    }

    /// Renders a `CGImage` into cached head and layer images, or returns the existing cache entry.
    nonisolated static func renderAndCacheImage(_ source: CGImage, for key: String) -> RenderedImageCache? {
        let nsKey = key as NSString

        if let cached = imageCache.object(forKey: nsKey) {
            return cached
        }

        // `CGImage.cropping(to:)` is top-left based, unlike `CIImage`, so the
        // constants map 1:1 without a vertical flip.
        let headRect = CGRect(
            x: MinecraftSkinConstants.headStartX,
            y: MinecraftSkinConstants.headStartY,
            width: MinecraftSkinConstants.headWidth,
            height: MinecraftSkinConstants.headHeight,
        )

        let layerRect = CGRect(
            x: MinecraftSkinConstants.layerStartX,
            y: MinecraftSkinConstants.layerStartY,
            width: MinecraftSkinConstants.layerWidth,
            height: MinecraftSkinConstants.layerHeight,
        )

        guard let headCGImage = source.cropping(to: headRect),
              let layerCGImage = source.cropping(to: layerRect) else {
            return nil
        }

        let hasLayerContent = hasNonTransparentPixels(layerCGImage)

        let cache = RenderedImageCache(headImage: headCGImage, layerImage: layerCGImage, hasLayerContent: hasLayerContent)
        imageCache.setObject(cache, forKey: nsKey, cost: cache.cost)
        return cache
    }
}
