//
//  JvmArgumentsBuilder.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Builds the generated JVM arguments from a game's saved settings at launch time.
enum JvmArgumentsBuilder {
    /// Builds the final advanced JVM arguments for the given game.
    ///
    /// Combines the generated arguments with the custom arguments and removes duplicates.
    static func build(for game: GameVersionInfo) -> [String] {
        let generatedArguments: [String]
        if game.garbageCollector != nil || game.optimizationPreset != nil {
            let javaVersion = game.javaVersion
            let garbageCollector = resolvedGarbageCollector(
                rawValue: game.garbageCollector,
                javaVersion: javaVersion,
            )
            let preset = resolvedPreset(
                rawValue: game.optimizationPreset,
                garbageCollector: garbageCollector,
            )
            generatedArguments = build(
                garbageCollector: garbageCollector,
                preset: preset,
                javaVersion: javaVersion,
            )
        } else {
            generatedArguments = []
        }

        let customArguments = (game.customJvmArguments ?? "")
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)

        var seen = Set<String>()
        return (generatedArguments + customArguments).filter { seen.insert($0).inserted }
    }

    /// Builds the generated JVM arguments for the given settings.
    static func build(
        garbageCollector: GarbageCollector,
        preset: OptimizationPreset,
        javaVersion: Int,
    ) -> [String] {
        var arguments = garbageCollector.arguments

        if garbageCollector == .g1gc {
            arguments.append(contentsOf: [
                "-XX:+ParallelRefProcEnabled",
                "-XX:MaxGCPauseMillis=200",
            ])

            if preset == .maximum {
                arguments.append(contentsOf: [
                    "-XX:+UnlockExperimentalVMOptions",
                    "-XX:+DisableExplicitGC",
                    "-XX:+AlwaysPreTouch",
                    "-XX:G1NewSizePercent=30",
                    "-XX:G1MaxNewSizePercent=40",
                    "-XX:G1HeapRegionSize=8M",
                    "-XX:G1ReservePercent=20",
                    "-XX:G1HeapWastePercent=5",
                    "-XX:G1MixedGCCountTarget=4",
                    "-XX:InitiatingHeapOccupancyPercent=15",
                    "-XX:G1MixedGCLiveThresholdPercent=90",
                    "-XX:G1RSetUpdatingPauseTimePercent=5",
                    "-XX:SurvivorRatio=32",
                    "-XX:MaxTenuringThreshold=1",
                ])
            }
        }

        if preset != .basic {
            arguments.append(contentsOf: [
                "-XX:+OptimizeStringConcat",
                "-XX:+OmitStackTraceInFastThrow",
            ])

            if javaVersion < 15 {
                arguments.append("-XX:+UseCompressedOops")
            } else if javaVersion < 25 {
                arguments.append(contentsOf: [
                    "-XX:+UseCompressedOops",
                    "-XX:+UseCompressedClassPointers",
                ])
            } else {
                arguments.append(contentsOf: [
                    "-XX:+UseCompressedOops",
                    "-XX:+UseCompressedClassPointers",
                    "-XX:+UseCompactObjectHeaders",
                ])
            }
        }

        if preset == .maximum {
            arguments.append("-Djava.net.preferIPv4Stack=true")
        }

        return arguments
    }

    private static func resolvedGarbageCollector(
        rawValue: String?,
        javaVersion: Int,
    ) -> GarbageCollector {
        if let rawValue,
           let garbageCollector = GarbageCollector(rawValue: rawValue),
           garbageCollector.isSupported(by: javaVersion) {
            return garbageCollector
        }
        return GarbageCollector.allCases.first { $0.isSupported(by: javaVersion) } ?? .g1gc
    }

    private static func resolvedPreset(
        rawValue: String?,
        garbageCollector: GarbageCollector,
    ) -> OptimizationPreset {
        let preset = rawValue.flatMap(OptimizationPreset.init(rawValue:)) ?? .balanced
        return preset == .maximum && garbageCollector != .g1gc ? .balanced : preset
    }
}
