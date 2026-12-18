//
//  LogSectionView.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

// Displays log files as selectable chips.
import SwiftUI

struct LogSectionView: View {
    let logs: [LogInfo]
    let isLoading: Bool

    var body: some View {
        GenericSectionView(
            title: GameOverviewItem.Kind.log.titleKey,
            items: logs,
            isLoading: isLoading,
            iconName: GameOverviewItem.Kind.log.systemImage,
        ) { log in
            logChip(for: log)
        }
    }

    private func logChip(for log: LogInfo) -> some View {
        FilterChip(
            title: log.name,
            action: {
                openInConsole(log.path)
            },
            iconName: GameOverviewItem.Kind.log.systemImage,
            maxTextWidth: 150,
        )
    }

    private func openInConsole(_ url: URL) {
        guard let consoleURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Console") else {
            AppLog.game.error("Console.app not found")
            return
        }

        NSWorkspace.shared.open([url], withApplicationAt: consoleURL, configuration: .init()) { _, error in
            if let error {
                AppLog.game.error("Failed to open log file: \(error.localizedDescription)")
            }
        }
    }
}
