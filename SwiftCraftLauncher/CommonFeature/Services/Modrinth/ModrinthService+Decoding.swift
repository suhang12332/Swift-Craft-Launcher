//
//  ModrinthService+Decoding.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Configures JSON decoding for Modrinth API date formats.
extension JSONDecoder {
    func configureForModrinth() {
        dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let dateStr = try container.decode(String.self)

            if let date = ModrinthDateFormatter.parse(dateStr) {
                return date
            }
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Invalid date: \(dateStr)",
            )
        }
    }
}

/// Shared formatters for Modrinth timestamps.
///
/// `ISO8601DateFormatter` is expensive to create, and a single version list can
/// contain hundreds of dates, so the formatters are created once and reused.
private enum ModrinthDateFormatter {
    /// Apple's `ISO8601DateFormatter` is thread-safe, but not annotated `Sendable`.
    nonisolated(unsafe) private static let withFractionalSeconds: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter
    }()

    nonisolated(unsafe) private static let withoutFractionalSeconds: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter
    }()

    static func parse(_ dateString: String) -> Date? {
        withFractionalSeconds.date(from: dateString)
            ?? withoutFractionalSeconds.date(from: dateString)
    }
}
