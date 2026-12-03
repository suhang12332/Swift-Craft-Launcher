//
//  CommonSheetView.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// A sheet view with header, body, and footer sections that adapts to content size.
struct CommonSheetView<Header: View, BodyContent: View, Footer: View>: View {
    @Environment(DIContainer.self)
    private var container
    private let header: () -> Header
    private let bodyContent: () -> BodyContent
    private let footer: () -> Footer

    init(
        @ViewBuilder header: @escaping () -> Header,
        @ViewBuilder body: @escaping () -> BodyContent,
        @ViewBuilder footer: @escaping () -> Footer,
    ) {
        self.header = header
        bodyContent = body
        self.footer = footer
    }

    var body: some View {
        VStack(spacing: 0) {
            header()
                .padding(.horizontal)
                .padding()
            Divider()
            if container.ui.generalSettingsManager.limitCommonSheetHeight {
                ScrollView {
                    bodyContent()
                        .padding(.horizontal)
                        .padding()
                }
                .frame(maxHeight: 400)
            } else {
                bodyContent()
                    .padding(.horizontal)
                    .padding()
            }
            Divider()
            footer()
                .padding(.horizontal)
                .padding()
        }
    }
}
