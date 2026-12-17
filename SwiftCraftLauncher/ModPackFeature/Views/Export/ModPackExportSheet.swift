//
//  ModPackExportSheet.swift
//  ModPackFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import FileTreeKit
import SwiftUI

/// A sheet for exporting a game profile as a modpack.
struct ModPackExportSheet: View {
    let gameInfo: GameVersionInfo
    @Environment(\.dismiss)
    private var dismiss
    @State private var viewModel: ModPackExportViewModel
    @FocusState private var isSummaryFocused: Bool

    init(gameInfo: GameVersionInfo) {
        self.gameInfo = gameInfo
        _viewModel = State(wrappedValue: ModPackExportViewModel())
    }

    var body: some View {
        CommonSheetView(
            header: { headerView },
            body: { bodyView },
            footer: { footerView },
        )
        .onDisappear {
            viewModel.cleanupAllData()
        }
        .onChange(of: viewModel.shouldShowSaveDialog) { _, shouldShow in
            if shouldShow, let tempPath = viewModel.completedExportPath {
                handleExportCompleted(tempFilePath: tempPath)
            }
        }
    }

    private var headerView: some View {
        HStack(alignment: .center, spacing: 12) {
            Text("modpack.export.title".localized())
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)

            Menu {
                ForEach(ModPackExportFormat.allCases, id: \.self) { format in
                    Button(format.displayName) {
                        viewModel.currentExportFormat = format
                    }
                }
            } label: {
                Text(viewModel.currentExportFormat.displayName)
            }
            .disabled(viewModel.exportState != .idle)
            .fixedSize()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var bodyView: some View {
        VStack(alignment: .leading, spacing: 24) {
            if viewModel.exportState == .idle, let error = viewModel.exportError {
                errorView(error: error)
            } else {
                exportFormView
            }

            if viewModel.exportState == .exporting || viewModel.exportState == .completed,
               viewModel.exportProgress.scanProgress != nil || viewModel.exportProgress.copyProgress != nil {
                progressItemsView
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private var exportFormView: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text("modpack.version".localized())
                    .font(.headline)
                TextField("modpack.export.version.placeholder".localized(), text: $viewModel.modPackVersion)
                    .textFieldStyle(.roundedBorder)
                    .focusable(false)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("modpack.export.summary".localized())
                    .font(.headline)
                TextField("modpack.export.summary.placeholder".localized(), text: $viewModel.summary)
                    .textFieldStyle(.roundedBorder)
                    .focused($isSummaryFocused)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("version.directory.tree".localized())
                    .font(.headline)
                FileTreeView(
                    rootURL: AppPaths.profileDirectory(gameName: gameInfo.gameName),
                    defaultSelectedNames: AppConstants.defaultFileTreeTopLevelSelections,
                ) { urls in
                    viewModel.selectedURLs = urls
                }
                .frame(maxWidth: .infinity)
                .frame(height: 300)
            }
        }
    }

    private var footerView: some View {
        HStack {
            Button("common.cancel".localized()) {
                if viewModel.exportState == .idle {
                    dismiss()
                } else {
                    viewModel.cancelExport()
                }
            }
            .keyboardShortcut(.cancelAction)

            Spacer()

            Button {
                isSummaryFocused = false
                if let tempPath = viewModel.completedExportPath {
                    handleExportCompleted(tempFilePath: tempPath)
                } else {
                    viewModel.startExport(gameInfo: gameInfo)
                }
            } label: {
                if viewModel.isExporting {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Text("modpack.export.button".localized())
                }
            }
            .keyboardShortcut(.defaultAction)
            .disabled(viewModel.isExporting)
        }
    }

    private var progressItemsView: some View {
        VStack(spacing: 16) {
            if let scanProgress = viewModel.exportProgress.scanProgress {
                progressRow(progress: scanProgress)
                    .id("scan-\(scanProgress.completed)-\(scanProgress.total)")
            }

            if let copyProgress = viewModel.exportProgress.copyProgress {
                progressRow(progress: copyProgress)
                    .id("copy-\(copyProgress.completed)-\(copyProgress.total)")
            }
        }
    }

    private func progressRow(progress: ModPackExporter.ExportProgress.ProgressItem) -> some View {
        FormSection {
            DownloadProgressRow(
                title: progress.title,
                progress: progress.progress,
                currentFile: progress.currentFile,
                completed: progress.completed,
                total: progress.total,
                version: nil,
            )
        }
        .frame(minHeight: 70)
    }

    private func errorView(error: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "square.and.arrow.up.trianglebadge.exclamationmark")
                .font(.system(size: 48))
                .symbolRenderingMode(.multicolor)
                .foregroundStyle(.secondary)
                .symbolVariant(.none)

            Text("modpack.export.failed".localized())
                .font(.headline)

            Text(error)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
        .frame(maxWidth: .infinity)
    }

    private func handleExportCompleted(tempFilePath: URL) {
        viewModel.markSaveDialogShown()

        ModPackSavePanel.present(
            fileURL: tempFilePath,
            format: viewModel.currentExportFormat,
            completion: handleSaveCompletion,
        )
    }

    private func handleSaveCompletion(_ result: Result<URL, Error>) {
        switch result {
        case let .success(url):
            AppLog.modPack.info("Modpack saved to: \(url.path)")
            viewModel.handleSaveSuccess()
            dismiss()
        case let .failure(error):
            if error is CancellationError {
                viewModel.handleSaveCancellation()
                return
            }
            AppLog.modPack.error("Failed to save file: \(error.localizedDescription)")
            viewModel.handleSaveFailure(error: error.localizedDescription)
        }
    }
}
