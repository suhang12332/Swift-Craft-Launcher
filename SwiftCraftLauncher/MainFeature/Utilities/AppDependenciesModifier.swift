//
//  AppDependenciesModifier.swift
//  MainFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// The app‑level dependencies shared by every scene.
struct AppDependencies {
    let playerListViewModel: PlayerListViewModel
    let gameRepository: GameRepository
    let container: DIContainer
    let gameActionsProvider: GameActionsProvider
}

/// Injects `AppDependencies` into the view hierarchy of a scene.
struct AppDependenciesModifier: ViewModifier {
    let dependencies: AppDependencies

    func body(content: Content) -> some View {
        content
            .environment(dependencies.playerListViewModel)
            .environment(dependencies.gameRepository)
            .environment(dependencies.container)
            .environment(dependencies.gameActionsProvider)
    }
}

extension View {
    /// Makes the app‑level dependencies available to the scene's views.
    func appDependencies(_ dependencies: AppDependencies) -> some View {
        modifier(AppDependenciesModifier(dependencies: dependencies))
    }
}
