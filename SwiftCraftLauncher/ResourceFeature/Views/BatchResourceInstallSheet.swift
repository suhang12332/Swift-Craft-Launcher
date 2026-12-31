//
//  BatchResourceInstallSheet.swift
//  ResourceFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// Sheet that resolves and installs several selected resources into a game at once.
struct BatchResourceInstallSheet: View {
    @Binding var isPresented: Bool

    @State private var viewModel: BatchResourceInstallViewModel

    /// Maximum height of the scrollable project list; shorter content keeps its natural height.
    private static let maxBodyHeight: CGFloat = 460

    init(
        projects: [ModrinthProject],
        details: [String: ModrinthProjectDetail],
        gameInfo: GameVersionInfo,
        isPresented: Binding<Bool>,
    ) {
        _isPresented = isPresented
        _viewModel = State(
            wrappedValue: BatchResourceInstallViewModel(
                projects: projects,
                details: details,
                game: gameInfo,
            ),
        )
    }

    var body: some View {
        ResourceInstallSheetScaffold(
            header: {
                GameNameTitleText(
                    formatKey: "global_resource.add_for_game",
                    gameName: viewModel.game.gameName,
                )
            },
            content: {
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        ForEach(viewModel.items) { item in
                            BatchResourceInstallRow(item: item, viewModel: viewModel)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 2)
                }
                .frame(maxHeight: Self.maxBodyHeight)
            },
            footer: {
                footerView
            },
            onDisappear: {
                viewModel.reportFailures()
                viewModel.cleanup()
            },
        )
        .task {
            await viewModel.prepare()
        }
        .onChange(of: viewModel.phase) { _, phase in
            if phase == .finished {
                isPresented = false
            }
        }
    }

    private var footerView: some View {
        HStack {
            Button("common.close".localized()) { isPresented = false }
            Spacer()
            if viewModel.phase != .finished {
                ResourceInstallActionButton(
                    titleKey: "global_resource.download",
                    isLoading: viewModel.isInstallLoading,
                    isDisabled: !viewModel.canInstall,
                    action: viewModel.startInstall,
                )
            }
        }
    }
}

/// One project row in the batch install sheet, showing its version and dependency pickers.
private struct BatchResourceInstallRow: View {
    let item: BatchInstallItem
    let viewModel: BatchResourceInstallViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let detail = item.detail {
                ModrinthProjectTitleView(projectDetail: detail)
            }
            if let statusText {
                Text(statusText)
                    .font(.subheadline)
                    .foregroundStyle(item.state == .failed ? Color.red : Color.secondary)
                    .padding(.top, 4)
            }
            if item.installViewModel.selectedVersion != nil {
                ResourceInstallVersionSection(
                    project: item.project,
                    resourceType: ResourceType.mod.rawValue,
                    game: viewModel.game,
                    showsDependencies: true,
                    loadsVersions: false,
                    viewModel: item.installViewModel,
                )
                .disabled(viewModel.phase != .ready)
            }
        }
    }

    private var statusText: String? {
        switch item.state {
        case let .skipped(reason):
            return reason.localizedText
        case .failed:
            return "resource.batch_install.failed".localized()
        case .success:
            return "resource.installed".localized()
        case .pending, .ready, .installing:
            return nil
        }
    }
}
