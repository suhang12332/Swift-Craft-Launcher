//
//  GeneralSettingsSections.swift
//  MainFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// A row that displays the current language and opens system language settings.
struct GeneralSettingsLanguageRow: View {
    let languageManager: LanguageManager

    var body: some View {
        LabeledContent("settings.language.picker".localized()) {
            Button {
                SystemSettings.open(AppConstants.SystemSettingsDeepLinks.localizationApps)
            } label: {
                Text(languageManager.selectedLanguageDisplayName)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                    .foregroundColor(.primary)
            }
            .help("settings.language.picker".localized())
        }
        CommonDescriptionText(text: "settings.language.translation.notice".localized())
    }
}

/// A row with a theme picker selector.
struct GeneralSettingsThemeRow: View {
    @Environment(ThemeManager.self)
    private var themeManager

    var body: some View {
        @Bindable var themeManager = themeManager
        Group {
            LabeledContent("settings.theme.picker".localized()) {
                ThemeSelectorView(selectedTheme: $themeManager.themeMode)
                    .fixedSize()
            }
            ThemeSelectorLabel()
        }
    }
}

/// A row for choosing the interface layout style.
struct GeneralSettingsInterfaceLayoutRow: View {
    @Environment(GeneralSettingsManager.self)
    private var generalSettings

    var body: some View {
        @Bindable var generalSettings = generalSettings
        LabeledContent("settings.interface_style.label".localized()) {
            Picker("", selection: $generalSettings.interfaceLayoutStyle) {
                ForEach(InterfaceLayoutStyle.allCases, id: \.self) { style in
                    Text(style.localizedName).tag(style)
                }
            }
            .labelsHidden()
            .fixedSize()
        }
    }
}

/// A row to toggle the macOS menu bar icon.
struct GeneralSettingsMenuBarIconRow: View {
    @Environment(GeneralSettingsManager.self)
    private var generalSettings

    var body: some View {
        @Bindable var generalSettings = generalSettings
        LabeledContent("settings.menu_bar_icon.label".localized()) {
            Toggle(
                "settings.menu_bar_icon.enable".localized(),
                isOn: $generalSettings.showMenuBarIcon,
            )
        }
    }
}

/// A row for configuring the launcher working directory.
struct GeneralSettingsWorkingDirectoryRow: View {
    @Environment(GeneralSettingsManager.self)
    private var generalSettings
    @Environment(GameRepository.self)
    private var gameRepository
    @State private var viewModel = GeneralSettingsViewModel()

    var body: some View {
        LabeledContent("settings.launcher_working_directory".localized()) {
            VStack(alignment: .leading, spacing: 8) {
                if !gameRepository.workingPathOptions.isEmpty {
                    Picker("", selection: Binding(
                        get: { generalSettings.currentWorkingPath },
                        set: {
                            guard $0 != generalSettings.launcherWorkingDirectory else { return }
                            generalSettings.launcherWorkingDirectory = $0
                        },
                    )) {
                        ForEach(gameRepository.workingPathOptions, id: \.path) { item in
                            Text(viewModel.workingPathDisplayString(for: item))
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .tag(item.path)
                                .help(item.path)
                        }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
                DirectorySettingRow(
                    path: generalSettings.currentWorkingPath,
                    description: "settings.working_directory.description".localized(),
                    onChoose: { viewModel.showDirectoryPicker = true },
                    onReset: { viewModel.resetWorkingDirectorySafely() },
                )
                .fixedSize()
                .fileImporter(isPresented: $viewModel.showDirectoryPicker, allowedContentTypes: [.folder], allowsMultipleSelection: false) { result in
                    viewModel.handleDirectoryImport(result)
                }
            }
        }
        .task(id: generalSettings.currentWorkingPath) {
            await gameRepository.refreshWorkingPathOptions()
        }
    }
}

/// A row that opens system network proxy settings.
struct GeneralSettingsSystemProxyRow: View {
    var body: some View {
        LabeledContent("settings.system_proxy.label".localized()) {
            Button("settings.system_proxy.open".localized()) {
                SystemSettings.open(AppConstants.SystemSettingsDeepLinks.networkProxies)
            }
        }
    }
}

/// A row to toggle the common sheet height limit.
struct GeneralSettingsCommonSheetHeightLimitRow: View {
    @Environment(GeneralSettingsManager.self)
    private var generalSettings

    var body: some View {
        @Bindable var generalSettings = generalSettings
        LabeledContent("settings.common_sheet_height_limit.label".localized()) {
            Toggle(
                "settings.common_sheet_height_limit.enable".localized(),
                isOn: $generalSettings.limitCommonSheetHeight,
            )
        }
    }
}
