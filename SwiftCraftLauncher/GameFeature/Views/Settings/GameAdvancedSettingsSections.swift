//
//  GameAdvancedSettingsSections.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI
import UniformTypeIdentifiers

/// A section for choosing the Java executable path for the current game.
struct GameAdvancedSettingsJavaPathSection: View {
    let viewModel: GameAdvancedSettingsViewModel
    @State private var showJavaPathPicker = false

    var body: some View {
        LabeledContent("settings.game.java.path".localized()) {
            DirectorySettingRow(
                title: "settings.game.java.path".localized(),
                path: viewModel.effectiveJavaPath,
                description: "settings.game.java.path.description".localized(),
                onChoose: { showJavaPathPicker = true },
                onReset: {
                    viewModel.resetJavaPathSafely()
                },
                content: {
                    InfoIconWithPopover(
                        text: viewModel.javaDetailsDescription,
                    )
                },
            )
            .fixedSize()
            .fileImporter(
                isPresented: $showJavaPathPicker,
                allowedContentTypes: [.item],
                allowsMultipleSelection: false,
            ) { result in
                Task {
                    await viewModel.handleJavaPathSelection(result)
                }
            }
        }
    }
}

/// A row for choosing the garbage collector for the current game.
struct GameAdvancedSettingsGarbageCollectorSection: View {
    let viewModel: GameAdvancedSettingsViewModel

    var body: some View {
        LabeledContent("settings.game.java.garbage_collector".localized()) {
            Picker("", selection: Binding(
                get: { viewModel.selectedGarbageCollector },
                set: { newValue in
                    viewModel.selectedGarbageCollector = newValue
                    viewModel.didSelectGarbageCollector()
                },
            )) {
                ForEach(viewModel.availableGarbageCollectors, id: \.self) { gc in
                    Text(gc.displayName).tag(gc)
                }
            }
            .labelsHidden()
            .fixedSize()
        }
        CommonDescriptionText(text: viewModel.selectedGarbageCollector.description)
    }
}

/// A row for choosing the performance optimization preset for the current game.
struct GameAdvancedSettingsPerformanceOptimizationSection: View {
    let viewModel: GameAdvancedSettingsViewModel

    var body: some View {
        LabeledContent("settings.game.java.performance_optimization".localized()) {
            Picker("", selection: Binding(
                get: { viewModel.optimizationPreset },
                set: { newValue in
                    viewModel.optimizationPreset = newValue
                    viewModel.didSelectOptimizationPreset()
                },
            )) {
                ForEach(viewModel.availableOptimizationPresets, id: \.self) { preset in
                    Text(preset.displayName).tag(preset)
                }
            }
            .labelsHidden()
            .fixedSize()
        }
        CommonDescriptionText(text: viewModel.optimizationPreset.description)
    }
}

/// A section with a range slider for the current game's memory allocation.
struct GameAdvancedSettingsMemorySection: View {
    @Environment(DIContainer.self)
    private var container
    let viewModel: GameAdvancedSettingsViewModel

    var body: some View {
        LabeledContent("settings.game.java.memory".localized()) {
            HStack {
                MiniRangeSlider(
                    range: Binding(
                        get: { viewModel.memoryRange },
                        set: { newValue in
                            viewModel.memoryRange = newValue
                            viewModel.didChangeMemoryRange()
                        },
                    ),
                    bounds:
                    Double(AppConstants.MemoryDefaults.xms) ... Double(container.ui.gameSettingsManager.maximumMemoryAllocation),
                )
                .frame(width: 200)
                .controlSize(.mini)
                Button("common.reset".localized()) {
                    viewModel.resetMemoryAllocation()
                }
            }
        }
        Text("\(Int(viewModel.memoryRange.lowerBound)) MB-\(Int(viewModel.memoryRange.upperBound)) MB")
            .font(.subheadline.monospacedDigit())
            .lineLimit(1)
            .truncationMode(.tail)
            .padding(.bottom, 4)
    }
}

/// A row for entering custom JVM arguments for the current game.
struct GameAdvancedSettingsCustomParametersSection: View {
    let viewModel: GameAdvancedSettingsViewModel

    var body: some View {
        LabeledContent("settings.game.java.custom_parameters".localized()) {
            TextField("", text: Binding(
                get: { viewModel.customJvmArguments },
                set: { newValue in
                    viewModel.customJvmArguments = newValue
                    viewModel.didChangeCustomJvmArguments()
                },
            ))
            .focusable(false)
            .labelsHidden()
            .textFieldStyle(.roundedBorder)
            .lineLimit(2 ... 4)
            .frame(width: 300)
        }
        CommonDescriptionText(text: "settings.game.java.custom_parameters.note".localized())
    }
}

/// A row for entering environment variables for the current game.
struct GameAdvancedSettingsEnvironmentVariablesSection: View {
    let viewModel: GameAdvancedSettingsViewModel

    var body: some View {
        LabeledContent("settings.game.java.environment_variables".localized()) {
            TextField("", text: Binding(
                get: { viewModel.environmentVariables },
                set: { newValue in
                    viewModel.environmentVariables = newValue
                    viewModel.didChangeEnvironmentVariables()
                },
            ))
            .focusable(false)
            .labelsHidden()
            .textFieldStyle(.roundedBorder)
            .frame(width: 300)
        }
        CommonDescriptionText(text: "settings.game.java.environment_variables.description".localized())
    }
}
