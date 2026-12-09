//
//  LoaderVersionPicker.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// A mod loader version menu with a header and inline loading indicator.
struct LoaderVersionPicker: View {
    @Binding var selection: String
    let versions: [String]
    let isLoading: Bool
    let isDisabled: Bool
    let spacing: CGFloat?

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            LoaderVersionHeader(isLoading: isLoading)
            CommonMenuPicker(selection: $selection) {
                ForEach(versions, id: \.self) { version in
                    Text(version).tag(version)
                }
            }
            .disabled(isDisabled)
        }
    }
}
