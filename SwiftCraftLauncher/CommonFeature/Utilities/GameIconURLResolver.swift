//
//  GameIconURLResolver.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Resolves game icon file URLs inside a game profile directory.
enum GameIconURLResolver {
    /// Returns the icon file URL when `iconPath` is non-empty.
    static func fileURL(
        iconPath: String,
        profileDirectory: URL,
    ) -> URL? {
        let trimmed = iconPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        return profileDirectory.appendingPathComponent(trimmed)
    }

    /// Appends a cache-busting query parameter derived from `refreshTrigger`.
    static func cacheBustedURL(baseURL: URL, refreshTrigger: UUID) -> URL {
        var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)
        components?.queryItems = [URLQueryItem(name: "refresh", value: refreshTrigger.uuidString)]
        return components?.url ?? baseURL
    }
}
