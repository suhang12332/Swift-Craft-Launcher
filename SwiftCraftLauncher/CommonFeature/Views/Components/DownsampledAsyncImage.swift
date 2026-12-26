//
//  DownsampledAsyncImage.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import CoreGraphics
import Foundation
import ImageIO
import SwiftUI

/// A drop-in replacement for `AsyncImage` that downsamples the decoded image to the
/// configured display size instead of decoding its full-resolution bitmap.
///
/// Pass the size in points that the image is displayed at (`targetSize` or `size`).
/// The longest side is multiplied by the display scale and passed to ImageIO as
/// `kCGImageSourceThumbnailMaxPixelSize`, with `kCGImageSourceShouldCacheImmediately`
/// so decoding happens off the main thread and the full-size bitmap is never decoded.
struct DownsampledAsyncImage<Content: View>: View {
    private let url: URL?
    private let targetSize: CGSize
    private let scale: CGFloat
    private let transaction: Transaction
    private let content: (AsyncImagePhase) -> Content

    @Environment(\.displayScale)
    private var displayScale
    @State private var phase: AsyncImagePhase = .empty

    /// Creates a view that loads and downsamples an image for the given display size.
    /// - Parameters:
    ///   - url: The image URL to load. Supports file and HTTP(S) URLs.
    ///   - targetSize: The size in points at which the image is displayed. Its longest side
    ///     determines the sampled pixel size together with the display scale.
    ///   - scale: An additional scale factor applied to the decoded image.
    ///   - transaction: The transaction to use when the phase changes.
    ///   - content: A closure that renders the current loading phase.
    init(
        url: URL?,
        targetSize: CGSize,
        scale: CGFloat = 1,
        transaction: Transaction = Transaction(),
        @ViewBuilder content: @escaping (AsyncImagePhase) -> Content,
    ) {
        self.url = url
        self.targetSize = targetSize
        self.scale = scale
        self.transaction = transaction
        self.content = content
    }

    /// Creates a view for a square image displayed at `size` points.
    init(
        url: URL?,
        size: CGFloat,
        scale: CGFloat = 1,
        transaction: Transaction = Transaction(),
        @ViewBuilder content: @escaping (AsyncImagePhase) -> Content,
    ) {
        self.init(
            url: url,
            targetSize: CGSize(width: size, height: size),
            scale: scale,
            transaction: transaction,
            content: content,
        )
    }

    var body: some View {
        content(phase)
            .task(id: LoadRequest(url: url, maxPixelSize: maxPixelSize)) {
                await load()
            }
            .onDisappear {
                guard let url else { return }
                URLCache.shared.removeCachedResponse(for: URLRequest(url: url))
            }
    }

    /// The longest side of the displayed frame converted to pixels.
    private var maxPixelSize: Int {
        let longestSide = max(targetSize.width, targetSize.height)
        let pixels = ceil(longestSide * displayScale * scale)
        return max(1, Int(pixels))
    }

    @MainActor
    private func load() async {
        guard let url else {
            withTransaction(transaction) { phase = .empty }
            return
        }

        withTransaction(transaction) { phase = .empty }
        do {
            let decodedImage = try await DownsampledImageLoader.image(
                for: url,
                maxPixelSize: maxPixelSize,
            )
            guard !Task.isCancelled else { return }
            let image = Image(decorative: decodedImage.cgImage, scale: displayScale * scale)
            withTransaction(transaction) { phase = .success(image) }
        } catch {
            guard !Task.isCancelled else { return }
            withTransaction(transaction) { phase = .failure(error) }
        }
    }

    private struct LoadRequest: Equatable, Sendable {
        let url: URL?
        let maxPixelSize: Int
    }
}

/// Errors thrown while loading or downsampling an image.
enum DownsampledImageError: Error {
    case invalidImageData
    case decodingFailed
}

/// A decoded, possibly downsampled image that can cross concurrency boundaries.
private struct DecodedImage: @unchecked Sendable {
    let cgImage: CGImage
}

/// Loads image data and decodes a downsampled thumbnail off the main actor.
private enum DownsampledImageLoader {
    static func image(for url: URL, maxPixelSize: Int) async throws -> DecodedImage {
        let data = try await loadData(from: url)
        try Task.checkCancellation()
        return try downsample(data: data, maxPixelSize: maxPixelSize)
    }

    private static func loadData(from url: URL) async throws -> Data {
        if url.isFileURL {
            return try Data(contentsOf: URL(fileURLWithPath: url.path))
        }

        let (data, response) = try await URLSession.shared.data(from: url)
        if let httpResponse = response as? HTTPURLResponse,
           !(200 ..< 300).contains(httpResponse.statusCode) {
            throw URLError(.badServerResponse)
        }
        return data
    }

    private static func downsample(data: Data, maxPixelSize: Int) throws -> DecodedImage {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            throw DownsampledImageError.invalidImageData
        }

        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            throw DownsampledImageError.decodingFailed
        }
        return DecodedImage(cgImage: cgImage)
    }
}
