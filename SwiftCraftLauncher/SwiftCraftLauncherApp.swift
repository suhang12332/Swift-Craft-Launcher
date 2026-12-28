//
//  SwiftCraftLauncherApp.swift
//  SwiftCraftLauncher
//
//  Swift Craft Launcher - A modern macOS Minecraft launcher
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU Affero General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//
//  This program is distributed in the hope that it will be useful,
//  but WITHOUT ANY WARRANTY; without even the implied warranty of
//  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//  GNU Affero General Public License for more details.
//
//  You should have received a copy of the GNU Affero General Public License
//  along with this program.  If not, see <https://www.gnu.org/licenses/>.
//
//  ADDITIONAL TERMS:
//  This program includes additional terms for source attribution and name usage.
//  See doc/ADDITIONAL_TERMS.md in the project root for details.

import Combine
import SwiftUI
import UserNotifications

/// The entry point and root scene of SwiftCraftLauncher.
@main
struct SwiftCraftLauncherApp: App {
    @State private var playerListViewModel: PlayerListViewModel
    @State private(set) var gameRepository: GameRepository
    @State private(set) var container = DIContainer.shared
    @State private var gameActionsProvider: GameActionsProvider

    @Environment(\.openSettings)
    private var openSettings

    /// Keeps the app‑wide lifecycle subscriptions alive.
    private var cancellables = Set<AnyCancellable>()

    /// Configures global services and applies app‑level settings.
    init() {
        let container = DIContainer.shared
        let playerListViewModel = PlayerListViewModel()
        let repository = GameRepository()
        let gameLaunchUseCase = GameLaunchUseCase(gameRepository: repository)
        _playerListViewModel = State(initialValue: playerListViewModel)
        _gameRepository = State(initialValue: repository)
        _gameActionsProvider = State(initialValue: GameActionsProvider(
            container: container,
            gameLaunchUseCase: gameLaunchUseCase,
            playerListViewModel: playerListViewModel,
        ))
        Self.configureURLCache()
        Self.configureNotifications(delegate: NotificationCenterDelegate.shared)

        NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)
            .sink { _ in ProgressDownloadManager.cleanup() }
            .store(in: &cancellables)

        DIContainer.shared.system.sparkleUpdateService.scheduleStartupCheckIfNeeded()
    }

    /// The app's scene hierarchy.
    var body: some Scene {
        Window(Bundle.main.appName, id: AppWindowID.main.rawValue) {
            MainView().appDependencies(dependencies)
                .environment(\.modPackInstallViewBuilder, .app)
                .preferredColorScheme(container.ui.themeManager.preferredColorScheme)
                .errorAlert(container.core.errorHandler)
                .windowOpener(container.ui.windowManager)
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified(showsTitle: false))
        .defaultSize(width: 1200, height: 800)
        .windowResizability(.contentMinSize)
        .applyRestorationBehaviorDisabled()
        .commands {
            SwiftCraftLauncherAppCommands(gameRepository: gameRepository)
        }

        Settings {
            SettingsView().appDependencies(dependencies)
                .preferredColorScheme(container.ui.themeManager.preferredColorScheme)
                .errorAlert(container.core.errorHandler, source: .settings)
        }

        auxiliaryWindowGroup()
            .windowStyle(.titleBar)
            .applyRestorationBehaviorDisabled()
            .windowResizability(.contentSize)

        MenuBarExtra(
            isInserted: .constant(container.ui.generalSettingsManager.showMenuBarIcon),
            content: {
                if container.ui.generalSettingsManager.showMenuBarIcon {
                    MenuBarExtraContentView {
                        openSettings()
                    }
                    .appDependencies(dependencies)
                }
            },
            label: {
                HStack {
                    Image(.menuIcon)
                        .renderingMode(.template)
                    if !gameRepository.games.isEmpty {
                        Text(" \(gameRepository.games.count)")
                    }
                }
            },
        )
    }

    /// The dependencies shared by the main window, settings and menu bar scenes.
    private var dependencies: AppDependencies {
        AppDependencies(
            playerListViewModel: playerListViewModel,
            gameRepository: gameRepository,
            container: container,
            gameActionsProvider: gameActionsProvider,
        )
    }

    /// Configures the shared URL cache with app‑defined capacity limits.
    private static func configureURLCache() {
        URLCache.shared = URLCache(
            memoryCapacity: AppConstants.URLCacheConfig.memoryCapacity,
            diskCapacity: AppConstants.URLCacheConfig.diskCapacity,
            diskPath: nil,
        )
    }

    /// Sets up the notification center delegate and requests authorization.
    /// - Parameter delegate: The delegate for `UNUserNotificationCenter`.
    private static func configureNotifications(delegate: UNUserNotificationCenterDelegate) {
        UNUserNotificationCenter.current().delegate = delegate
        Task {
            await NotificationManager.requestAuthorizationIfNeeded()
        }
    }
}
