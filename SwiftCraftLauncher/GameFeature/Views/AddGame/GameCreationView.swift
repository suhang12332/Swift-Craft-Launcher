//
//  GameCreationView.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

// A view for creating a new game instance with version, mod loader, and name configuration.
import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

private enum Constants {
    static let formSpacing: CGFloat = 16
    static let iconSize: CGFloat = 80
    static let cornerRadius: CGFloat = 12
}

struct GameCreationView: View {
    @State private var lazyViewModel: LazyViewModel<GameCreationViewModel>

    private let formState: GameFormState
    private let onRequestImagePicker: () -> Void
    private let onSetImagePickerHandler: (@escaping (Result<[URL], Error>) -> Void) -> Void

    init(
        configuration: GameFormConfiguration,
        onRequestImagePicker: @escaping () -> Void,
        onSetImagePickerHandler: @escaping (@escaping (Result<[URL], Error>) -> Void) -> Void,
    ) {
        formState = configuration.state
        self.onRequestImagePicker = onRequestImagePicker
        self.onSetImagePickerHandler = onSetImagePickerHandler
        _lazyViewModel = State(
            wrappedValue: LazyViewModel {
                if let existing = configuration.state.contentViewModel as? GameCreationViewModel {
                    return existing
                }
                let viewModel = GameCreationViewModel(configuration: configuration)
                configuration.state.contentViewModel = viewModel
                return viewModel
            },
        )
    }

    private var viewModel: GameCreationViewModel {
        lazyViewModel.value
    }

    var body: some View {
        formContentView
            .gameFormLifecycle(viewModel: viewModel, state: formState) {
                onSetImagePickerHandler(viewModel.handleImagePickerResult)
            }
            .onChange(of: viewModel.selectedLoaderVersion) { oldValue, newValue in
                if oldValue != newValue {
                    viewModel.updateParentState()
                }
            }
            .onChange(of: viewModel.selectedModLoader) { oldValue, newLoader in
                if oldValue != newLoader {
                    viewModel.handleModLoaderChange(newLoader)
                }
            }
            .onChange(of: viewModel.selectedGameVersion) { oldValue, newVersion in
                if oldValue != newVersion {
                    viewModel.handleGameVersionChange(newVersion)
                }
            }
    }

    private var formContentView: some View {
        VStack {
            gameIconAndVersionSection
            if !GameLoader.isVanilla(viewModel.selectedModLoader) {
                loaderVersionPicker
            }
            gameNameSection

            if viewModel.shouldShowProgress {
                downloadProgressSection
            }
        }
    }

    private var gameIconAndVersionSection: some View {
        FormSection {
            HStack(alignment: .top, spacing: Constants.formSpacing + 6) {
                gameIconView
                gameVersionAndLoaderView
            }
        }
    }

    private var gameIconView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("game.form.icon".localized())
                .font(.headline)

            iconContainer
                .applyPointerHandIfAvailable()
                .onTapGesture {
                    if !viewModel.gameInstaller.progress.isDownloading {
                        onRequestImagePicker()
                    }
                }
                .onDrop(of: [UTType.image.identifier], isTargeted: nil) { providers in
                    if !viewModel.gameInstaller.progress.isDownloading {
                        return viewModel.handleImageDrop(providers)
                    } else {
                        return false
                    }
                }
        }
        .disabled(viewModel.gameInstaller.progress.isDownloading)
    }

    private var iconContainer: some View {
        ZStack {
            if let url = viewModel.pendingIconURLForDisplay {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case let .success(image):
                        image
                            .resizable()
                            .interpolation(.none)
                            .scaledToFill()
                            .frame(
                                width: Constants.iconSize,
                                height: Constants.iconSize,
                            )
                            .clipShape(
                                RoundedRectangle(
                                    cornerRadius: Constants.cornerRadius,
                                ),
                            )
                            .contentShape(.rect)
                    case .failure:
                        iconPlaceholderView
                    default:
                        ProgressView()
                            .controlSize(.small)
                    }
                }
                .removeURLCacheOnDisappear(for: url)
                .id(url.absoluteString)
            } else {
                iconPlaceholderView
            }
        }
        .frame(width: Constants.iconSize, height: Constants.iconSize)
    }

    private var iconPlaceholderView: some View {
        VStack(spacing: 12) {
            Image(systemName: "photo.badge.plus")
                .symbolRenderingMode(.multicolor)
                .symbolVariant(.none)
                .fontWeight(.regular)
                .font(.title3)
        }
        .frame(maxWidth: .infinity, minHeight: 80)
        .background(emptyDropBackground())
    }

    private var gameVersionAndLoaderView: some View {
        VStack(alignment: .leading, spacing: Constants.formSpacing) {
            modLoaderPicker
            versionPicker
        }
    }

    private var versionPicker: some View {
        @Bindable var vm = viewModel
        return CustomVersionPicker(
            selected: $vm.selectedGameVersion,
            availableVersions: viewModel.availableVersions,
            time: $vm.versionTime,
        ) { version in
            await ModrinthService.queryVersionTime(from: version)
        }
        .disabled(viewModel.gameInstaller.progress.isDownloading)
    }

    private var modLoaderPicker: some View {
        @Bindable var vm = viewModel
        return VStack(alignment: .leading, spacing: 8) {
            Text("game.form.modloader".localized())
                .font(.headline)
            CommonMenuPicker(
                selection: $vm.selectedModLoader,
            ) {
                ForEach(GameLoader.allCases) { loader in
                    Text(loader.labelName).tag(loader.rawValue)
                }
            }
            .disabled(viewModel.gameInstaller.progress.isDownloading)
        }
        .onChange(of: viewModel.selectedModLoader) { _, _ in
            viewModel.availableLoaderVersions = []
        }
    }

    private var loaderVersionPicker: some View {
        @Bindable var vm = viewModel
        return LoaderVersionPicker(
            selection: $vm.selectedLoaderVersion,
            versions: viewModel.availableLoaderVersions,
            isLoading: viewModel.isLoadingLoaderVersions,
            isDisabled: viewModel.gameInstaller.progress.isDownloading || viewModel.availableLoaderVersions.isEmpty,
            spacing: 8,
        )
    }

    private var gameNameSection: some View {
        FormSection {
            GameNameInputView(
                gameName: viewModel.gameNameValidator.gameNameBinding,
                isGameNameDuplicate: viewModel.gameNameValidator.isGameNameDuplicateBinding,
                isDisabled: viewModel.gameInstaller.progress.isDownloading,
            )
        }
    }

    private var downloadProgressSection: some View {
        DownloadProgressSection(
            gameInstaller: viewModel.gameInstaller,
            selectedModLoader: viewModel.selectedModLoader,
        )
    }
}
