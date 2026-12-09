//
//  ResourceInstallSheetScaffold.swift
//  ResourceFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// Common chrome for resource install sheets: styled header, shared footer, and cleanup.
struct ResourceInstallSheetScaffold<Header: View, Content: View>: View {
    let viewModel: ResourceInstallViewModel
    @Binding var isPresented: Bool
    let preloadedDetail: ModrinthProjectDetail?
    private let header: () -> Header
    private let content: () -> Content

    init(
        viewModel: ResourceInstallViewModel,
        isPresented: Binding<Bool>,
        preloadedDetail: ModrinthProjectDetail?,
        @ViewBuilder header: @escaping () -> Header,
        @ViewBuilder content: @escaping () -> Content,
    ) {
        self.viewModel = viewModel
        _isPresented = isPresented
        self.preloadedDetail = preloadedDetail
        self.header = header
        self.content = content
    }

    var body: some View {
        CommonSheetView(
            header: {
                header()
                    .font(.headline)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
            },
            body: content,
            // swiftlint:disable:next trailing_closure
            footer: {
                ResourceInstallFooterView(
                    projectDetail: preloadedDetail,
                    viewModel: viewModel,
                    isPresented: $isPresented,
                )
            },
        )
        .onDisappear {
            viewModel.cleanup()
        }
    }
}
