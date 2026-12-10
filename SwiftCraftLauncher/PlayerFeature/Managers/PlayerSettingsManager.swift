//
//  PlayerSettingsManager.swift
//  PlayerFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// Manages player-related settings persisted in `UserDefaults`.
@Observable
final class PlayerSettingsManager {
    /// A Boolean value indicating whether third-party (Yggdrasil) login is enabled.
    var enableThirdPartyLogin: Bool = Defaults.loadBool(forKey: AppConstants.UserDefaultsKeys.enableThirdPartyLogin) {
        didSet { Defaults.save(enableThirdPartyLogin, forKey: AppConstants.UserDefaultsKeys.enableThirdPartyLogin) }
    }

    /// A Boolean value indicating whether to use an ephemeral browser session for web login.
    var enableEphemeralWebLogin: Bool = Defaults.loadBool(forKey: AppConstants.UserDefaultsKeys.enableEphemeralWebLogin) {
        didSet { Defaults.save(enableEphemeralWebLogin, forKey: AppConstants.UserDefaultsKeys.enableEphemeralWebLogin) }
    }

    /// The default Yggdrasil authentication server base URL for offline login.
    var defaultYggdrasilServerBaseURL: String = Defaults.loadString(forKey: AppConstants.UserDefaultsKeys.defaultYggdrasilServerBaseURL) {
        didSet { Defaults.save(defaultYggdrasilServerBaseURL, forKey: AppConstants.UserDefaultsKeys.defaultYggdrasilServerBaseURL) }
    }

    /// A Boolean value indicating whether the history skin library is enabled.
    ///
    /// This feature is only available for premium (Mojang/Microsoft) accounts.
    var enableHistorySkinLibrary: Bool = Defaults.loadBool(forKey: AppConstants.UserDefaultsKeys.enableHistorySkinLibrary) {
        didSet { Defaults.save(enableHistorySkinLibrary, forKey: AppConstants.UserDefaultsKeys.enableHistorySkinLibrary) }
    }
}
