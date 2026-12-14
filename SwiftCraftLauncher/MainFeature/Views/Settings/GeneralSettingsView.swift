//
//  GeneralSettingsView.swift
//  MainFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// A view for configuring general launcher settings.
public struct GeneralSettingsView: View {
    @Environment(DIContainer.self)
    private var container

    public init() { }

    public var body: some View {
        Form {
            GeneralSettingsLanguageRow(languageManager: container.ui.languageManager)
            GeneralSettingsThemeRow()
                .environment(container.ui.themeManager)
            GeneralSettingsInterfaceLayoutRow()
                .environment(container.ui.generalSettingsManager)
            GeneralSettingsMenuBarIconRow()
                .environment(container.ui.generalSettingsManager)
            spacerView()
            GeneralSettingsWorkingDirectoryRow()
                .environment(container.ui.generalSettingsManager)
            spacerView()
            GeneralSettingsSystemProxyRow()
            GeneralSettingsCommonSheetHeightLimitRow()
                .environment(container.ui.generalSettingsManager)
        }
        .errorHandler(container.core.errorHandler)
    }
}
