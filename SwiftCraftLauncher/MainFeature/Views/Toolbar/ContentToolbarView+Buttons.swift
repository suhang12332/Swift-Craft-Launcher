//
//  ContentToolbarView+Buttons.swift
//  MainFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import MinecraftFriendsKit
import SwiftUI

/// Dismisses a sheet binding after a 0.3s delay, allowing the sheet animation to complete
/// before resetting auth state.
private func delayedDismiss(_ binding: Binding<Bool>, execute work: @escaping @MainActor @Sendable () -> Void) {
    binding.wrappedValue = false
    Task { @MainActor in
        try? await Task.sleep(for: .milliseconds(300))
        work()
    }
}

struct AddGameToolbarButton: View {
    @Environment(DIContainer.self)
    private var container
    @Environment(PlayerListViewModel.self)
    private var playerListViewModel

    private var presenter: AddGameFormPresenter {
        container.ui.addGameFormPresenter
    }

    var body: some View {
        ToolbarButton {
            if presenter.hasMinimizedSession {
                presenter.restore()
            } else if playerListViewModel.currentPlayer == nil {
                container.core.errorHandler.presentResourcePrecondition(.noPlayer)
            } else {
                presenter.present()
            }
        } label: {
            if presenter.showsDownloadIcon {
                Label("game.form.title".localized(), systemImage: "arrow.down.circle")
            } else {
                Label("game.form.title".localized(), systemImage: "plus")
            }
        }
        .help("game.form.title".localized())
        .sheet(
            isPresented: Binding(
                get: { presenter.isPresented },
                set: { isPresented in
                    if !isPresented {
                        presenter.handleSheetDismissRequest()
                    }
                },
            ),
            onDismiss: {
                presenter.sheetDidDisappear()
            },
            content: {
                if let session = presenter.session {
                    GameFormView(session: session)
                        .presentationBackgroundInteraction(.automatic)
                }
            },
        )
    }
}

struct AddPlayerToolbarButton: View {
    @Environment(DIContainer.self)
    private var container
    @Environment(PlayerListViewModel.self)
    private var playerListViewModel

    @State private var showSheet = false

    var body: some View {
        ToolbarButton {
            showSheet = true
        } label: {
            Label("player.add".localized(), systemImage: "person.badge.plus")
        }
        .help("player.add".localized())
        .sheet(isPresented: $showSheet) {
            AddPlayerSheetView(
                onCancel: {
                    delayedDismiss($showSheet) {
                        container.system.minecraftAuthService.clearAuthenticationData()
                    }
                },
                onLogin: { profile in
                    AppLog.main.debug("Premium login successful, user: \(profile.name)")
                    Task {
                        _ = await playerListViewModel.addOnlinePlayer(profile: profile)
                        container.system.premiumAccountFlagManager.setPremiumAccountAdded()
                        delayedDismiss($showSheet) {
                            container.system.minecraftAuthService.clearAuthenticationData()
                        }
                    }
                },
                onYggdrasilLogin: { profile in
                    AppLog.main.debug("Yggdrasil login successful, user: \(profile.name)")
                    Task {
                        await OfflineUserServerMap.setServer(profile)
                        _ = await playerListViewModel.addOnlinePlayer(profile: profile)
                        delayedDismiss($showSheet) {
                            container.system.yggdrasilAuthService.logout()
                        }
                    }
                },
            )
        }
    }
}

struct SkinToolbarButton: View {
    let isLoadingSkin: Bool
    let currentPlayer: Player?
    let viewModel: ContentToolbarViewModel
    @State private var showSheet = false

    var body: some View {
        ToolbarButton {
            Task {
                await viewModel.preloadSkinDataForManager(player: currentPlayer)
                if currentPlayer != nil, !Task.isCancelled {
                    showSheet = true
                }
            }
        } label: {
            if isLoadingSkin {
                ProgressView()
                    .controlSize(.small)
            } else {
                Label("skin.title".localized(), systemImage: "tshirt")
            }
        }
        .help("skin.title".localized())
        .disabled(isLoadingSkin)
        .sheet(isPresented: $showSheet) {
            SkinToolDetailView(
                preloadedSkinInfo: viewModel.preloadedSkinInfo,
                preloadedProfile: viewModel.preloadedProfile,
            )
            .onDisappear {
                viewModel.clearPreloadedSkinData()
            }
        }
    }
}

private struct MinecraftFriendsSheetPresentation: Identifiable {
    let id: String
}

struct MinecraftFriendsToolbarButton: View {
    @Environment(DIContainer.self)
    private var container

    let currentPlayer: Player?
    let viewModel: MinecraftFriendsSheetViewModel
    @State private var presentation: MinecraftFriendsSheetPresentation?
    @State private var host: MinecraftFriendsSheetHostAdapter?

    var body: some View {
        ToolbarButton {
            guard let p = currentPlayer else { return }
            let host = MinecraftFriendsSheetHostAdapter(player: p)
            self.host = host
            viewModel.prepare(playerId: p.id, host: host)
            presentation = MinecraftFriendsSheetPresentation(id: p.id)
        } label: {
            Label("minecraft.friends.toolbar.title".localized(), systemImage: "person.2")
        }
        .help("minecraft.friends.toolbar.help".localized())
        .sheet(item: $presentation) { presentation in
            MinecraftFriendsSheetView(
                playerId: presentation.id,
                viewModel: viewModel,
                localize: MinecraftFriendsSheetLocalize.resolver(
                    localeIdentifier: { container.ui.languageManager.selectedLanguage },
                    fallback: { $0.localized() },
                ),
                limitBodyScrollHeight: container.ui.generalSettingsManager.limitCommonSheetHeight,
            ) { _, url in
                Group {
                    if let u = url, !u.isEmpty {
                        MinecraftSkinUtils(type: .url, src: u, size: 40)
                    } else {
                        ProgressView()
                            .controlSize(.small)
                            .frame(width: 40, height: 40)
                    }
                }
            }
        }
    }
}
