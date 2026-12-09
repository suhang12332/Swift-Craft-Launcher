//
//  AvatarPlaceholderView.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// A placeholder displayed while an avatar is loading or unavailable.
struct AvatarPlaceholderView: View {
    var showLoading: Bool = false

    var body: some View {
        Rectangle()
            .foregroundColor(.gray.opacity(0.3))
            .overlay {
                if showLoading {
                    ProgressView()
                        .controlSize(.small)
                }
            }
    }
}
