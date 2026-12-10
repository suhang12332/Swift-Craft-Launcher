//
//  LoaderVersionHeader.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// Header for a mod loader version picker with an inline loading indicator.
struct LoaderVersionHeader: View {
    let isLoading: Bool

    var body: some View {
        HStack {
            Text("game.form.loader.version".localized())
                .font(.headline)
            Spacer()
            if isLoading {
                ProgressView()
                    .controlSize(.small)
                    .scaleEffect(0.85)
            }
        }
    }
}
