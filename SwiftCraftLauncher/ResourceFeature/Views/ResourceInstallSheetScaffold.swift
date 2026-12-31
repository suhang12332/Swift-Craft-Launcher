//
//  ResourceInstallSheetScaffold.swift
//  ResourceFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// Common chrome for resource install sheets: styled header, shared layout, and cleanup.
struct ResourceInstallSheetScaffold<Header: View, Content: View, Footer: View>: View {
    private let header: () -> Header
    private let content: () -> Content
    private let footer: () -> Footer
    private let onDisappear: () -> Void

    init(
        @ViewBuilder header: @escaping () -> Header,
        @ViewBuilder content: @escaping () -> Content,
        @ViewBuilder footer: @escaping () -> Footer,
        onDisappear: @escaping () -> Void,
    ) {
        self.header = header
        self.content = content
        self.footer = footer
        self.onDisappear = onDisappear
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
            footer: footer,
        )
        .onDisappear(perform: onDisappear)
    }
}

extension ResourceInstallSheetScaffold where Footer == ResourceInstallFooterView {
    init(
        viewModel: ResourceInstallViewModel,
        isPresented: Binding<Bool>,
        preloadedDetail: ModrinthProjectDetail?,
        @ViewBuilder header: @escaping () -> Header,
        @ViewBuilder content: @escaping () -> Content,
    ) {
        self.init(
            header: header,
            content: content,
            footer: {
                ResourceInstallFooterView(
                    projectDetail: preloadedDetail,
                    viewModel: viewModel,
                    isPresented: isPresented,
                )
            },
            onDisappear: { viewModel.cleanup() },
        )
    }
}
