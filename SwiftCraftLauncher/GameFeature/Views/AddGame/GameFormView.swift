//
//  GameFormView.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

// A form view for creating games or importing mod packs.
import SwiftUI
import UniformTypeIdentifiers

enum GameFormMode {
    case creation
    case modPack(ModPackInstallSource)
}

struct GameFormView: View {
    enum FilePickerType {
        case modPack
        case gameIcon
    }

    @State private var session: GameFormSession
    @State private var showFilePicker = false
    @State private var filePickerType: FilePickerType = .modPack
    @State private var imagePickerHandler: ((Result<[URL], Error>) -> Void)?
    @State private var importViewModel = GameFormImportViewModel()
    @Environment(\.modPackInstallViewBuilder)
    private var modPackInstallViewBuilder

    private enum ImportModePickerValue: Hashable {
        case manual
        case modPack
        case download
    }

    init(session: GameFormSession) {
        _session = State(initialValue: session)
    }

    private var formState: GameFormState {
        session.state
    }

    private var mode: GameFormMode {
        get { session.mode }
        nonmutating set { session.mode = newValue }
    }

    /// The configuration handed to whichever content view is showing.
    private var configuration: GameFormConfiguration {
        GameFormConfiguration(state: formState, close: session.onClose)
    }

    var body: some View {
        CommonSheetView(
            header: { headerView },
            body: {
                VStack {
                    switch mode {
                    case .creation:
                        GameCreationView(
                            configuration: configuration,
                            onRequestImagePicker: {
                                filePickerType = .gameIcon
                                showFilePicker = true
                            },
                            onSetImagePickerHandler: { handler in
                                imagePickerHandler = handler
                            },
                        )
                    case let .modPack(source):
                        Group {
                            if let modPackInstallViewBuilder {
                                modPackInstallViewBuilder.makeView(
                                    source: source,
                                    configuration: configuration,
                                )
                            } else {
                                Text("modpack.install.unavailable".localized())
                            }
                        }
                        .id(source.id)
                    }
                }
            },
            footer: { footerView },
        )
        .fileImporter(
            isPresented: $showFilePicker,
            allowedContentTypes: {
                switch filePickerType {
                case .modPack:
                    return [
                        UTType(filenameExtension: AppConstants.FileExtensions.mrpack) ?? UTType.data,
                        .zip,
                        UTType(filenameExtension: AppConstants.FileExtensions.zip) ?? UTType.zip,
                    ]
                case .gameIcon:
                    return [.png, .jpeg, .gif]
                }
            }(),
            allowsMultipleSelection: false,
        ) { result in
            switch filePickerType {
            case .modPack:
                Task {
                    if let file = await importViewModel.prepareModPackFile(from: result) {
                        mode = .modPack(.local(file))
                    }
                }
            case .gameIcon:
                imagePickerHandler?(result)
            }
        }
    }

    private var headerView: some View {
        HStack {
            Text(currentModeTitle)
                .font(.headline)
            Spacer()
            if showsImportModePicker {
                importModePicker
            }
        }
    }

    private var showsImportModePicker: Bool {
        if case .modPack(.project) = mode {
            return false
        }
        return true
    }

    private var currentModeTitle: String {
        switch mode {
        case .creation:
            return "game.form.mode.manual".localized()
        case let .modPack(source):
            switch source {
            case .local:
                return "modpack.import.title".localized()
            case .remoteURL:
                return "global_resource.download".localized()
            case .project:
                return "modpack.download.title".localized()
            }
        }
    }

    private func selectImportMode(_ newValue: ImportModePickerValue) {
        formState.isFormValid = false
        formState.isLoadingLoaderVersions = false
        switch newValue {
        case .manual:
            mode = .creation
        case .modPack:
            filePickerType = .modPack
            showFilePicker = true
        case .download:
            mode = .modPack(.remoteURL)
        }
    }

    private var importModePicker: some View {
        Menu {
            Button("game.form.mode.manual".localized()) {
                selectImportMode(.manual)
            }
            Button("modpack.import.title".localized()) {
                selectImportMode(.modPack)
            }
            Button("global_resource.download".localized()) {
                selectImportMode(.download)
            }
        } label: {
            Text(currentModeTitle)
        }
        .fixedSize(horizontal: true, vertical: false)
        .help("modpack.import.title".localized())
    }

    private var footerView: some View {
        HStack {
            cancelButton
            if formState.isDownloading {
                hideButton
            }
            Spacer()
            confirmButton
        }
    }

    private var cancelButton: some View {
        Button {
            formState.requestCancel()
        } label: {
            Text(formState.isDownloading ? "common.stop".localized() : "common.cancel".localized())
        }
        .keyboardShortcut(.cancelAction)
    }

    private var hideButton: some View {
        Button {
            session.onHide()
        } label: {
            Text("game.form.hide".localized())
        }
        .help("game.form.hide".localized())
    }

    private var confirmButton: some View {
        Button {
            formState.requestConfirm()
        } label: {
            HStack {
                if formState.isDownloading || formState.isLoadingLoaderVersions {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    let buttonText: String = {
                        switch mode {
                        case .creation:
                            return "common.confirm".localized()
                        case let .modPack(source):
                            switch source {
                            case .local:
                                return "modpack.import.button".localized()
                            case .remoteURL:
                                return "common.confirm".localized()
                            case .project:
                                return "global_resource.download".localized()
                            }
                        }
                    }()
                    Text(buttonText)
                }
            }
        }
        .keyboardShortcut(.defaultAction)
        .disabled(!formState.isFormValid || formState.isDownloading || formState.isLoadingLoaderVersions)
    }
}
