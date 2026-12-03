//
//  GameSettingsView.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

// Global game settings view for API source, memory allocation, Java runtime, and cache management.
import Foundation
import SwiftUI

public struct GameSettingsView: View {
    @Environment(GameSettingsManager.self)
    private var gameSettingsManager
    @Environment(DIContainer.self)
    private var container

    @State private var viewModel: GameSettingsJavaRuntimeViewModel

    // periphery:ignore - used indirectly through $ binding
    @State private var globalMemoryRange: ClosedRange<Double> = Double(AppConstants.MemoryDefaults.xms) ... Double(AppConstants.MemoryDefaults.xmx)

    // periphery:ignore - used indirectly through $ binding
    @State private var concurrentDownloadsDraft: Double = 64

    public init() {
        _viewModel = State(initialValue: GameSettingsJavaRuntimeViewModel())
    }

    public var body: some View {
        Form {
            GameSettingsAPISourceRow()
            GameSettingsModPackExportFormatRow()
            spacerView()
            GameSettingsConcurrentDownloadsRow(draft: $concurrentDownloadsDraft)
            GameSettingsIncludeSnapshotsRow()
            GameSettingsMemoryPressureWarningRow()
            GameSettingsSyncLanguageRow()
            spacerView()
            GameSettingsMemoryAllocationSection(range: $globalMemoryRange)
            spacerView()
            GameSettingsJavaRuntimeRow(viewModel: viewModel)
        }
        .environment(gameSettingsManager)
        .onAppear {
            viewModel.refreshInstalledRuntimes(showScanningIndicator: true)
        }
        .onChange(of: container.system.javaDownloadManager.isWindowVisible) { _, isVisible in
            if !isVisible {
                viewModel.refreshInstalledRuntimes(showScanningIndicator: false)
            }
        }
    }
}
