//
//  GeneralSettingsManager.swift
//  CommonFeature
//
//  Manages general application settings including downloads and layout preferences.
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import SwiftUI

/// The interface layout style for the main window.
public enum InterfaceLayoutStyle: String, CaseIterable {
    case classic
    case focused

    public var localizedName: String {
        "settings.interface_style.\(rawValue)".localized()
    }
}

/// Manages general application settings including downloads and layout preferences.
@Observable
final class GeneralSettingsManager {
    var limitCommonSheetHeight: Bool = Defaults.loadBool(forKey: AppConstants.UserDefaultsKeys.limitCommonSheetHeight) {
        didSet { Defaults.save(limitCommonSheetHeight, forKey: AppConstants.UserDefaultsKeys.limitCommonSheetHeight) }
    }

    /// Whether the macOS menu bar icon is visible.
    var showMenuBarIcon: Bool = Defaults.loadBool(forKey: AppConstants.UserDefaultsKeys.showMenuBarIcon, defaultValue: false) {
        didSet { Defaults.save(showMenuBarIcon, forKey: AppConstants.UserDefaultsKeys.showMenuBarIcon) }
    }

    var launcherWorkingDirectory: String = Defaults.loadString(forKey: AppConstants.UserDefaultsKeys.launcherWorkingDirectory, defaultValue: AppPaths.launcherSupportDirectory.path) {
        didSet {
            Defaults.save(launcherWorkingDirectory, forKey: AppConstants.UserDefaultsKeys.launcherWorkingDirectory)
        }
    }

    var interfaceLayoutStyle: InterfaceLayoutStyle = Defaults.loadEnum(forKey: AppConstants.UserDefaultsKeys.interfaceLayoutStyle, defaultValue: .classic) {
        didSet { Defaults.save(interfaceLayoutStyle.rawValue, forKey: AppConstants.UserDefaultsKeys.interfaceLayoutStyle) }
    }

    /// The current working path, falling back to the default support directory when empty.
    var currentWorkingPath: String {
        launcherWorkingDirectory.isEmpty ? AppPaths.launcherSupportDirectory.path : launcherWorkingDirectory
    }
}
