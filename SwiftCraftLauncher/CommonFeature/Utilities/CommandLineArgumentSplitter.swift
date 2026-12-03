//
//  CommandLineArgumentSplitter.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Splits a command-line style string into individual arguments.
enum CommandLineArgumentSplitter {
    /// Splits the input on whitespace while keeping quoted values together.
    /// - Parameter raw: The raw argument string.
    /// - Returns: The parsed arguments.
    static func split(_ raw: String) -> [String] {
        var arguments: [String] = []
        var current = ""
        var quote: Character?
        var isQuoted = false

        for character in raw {
            if let activeQuote = quote {
                if character == activeQuote {
                    quote = nil
                } else {
                    current.append(character)
                }
            } else if character == "\"" || character == "'" {
                quote = character
                isQuoted = true
            } else if character.isWhitespace {
                if isQuoted || !current.isEmpty {
                    arguments.append(current)
                    current = ""
                    isQuoted = false
                }
            } else {
                current.append(character)
            }
        }

        if isQuoted || !current.isEmpty {
            arguments.append(current)
        }

        return arguments
    }
}
