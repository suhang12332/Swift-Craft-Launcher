//
//  ToolbarButtonActiveState.swift
//  MainFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// Keep the native toolbar foreground unless a button has a semantic color.
/// SwiftUI toolbar buttons do not reliably dim alongside AppKit menus when
/// the window loses focus. Dim only the label and restore it on rollover.
struct ToolbarButton<Content: View>: View {
    @Environment(\.appearsActive)
    private var appearsActive
    @Environment(\.isEnabled)
    private var isEnabled
    @State private var isHovered = false

    private let activeColor: Color?
    private let action: () -> Void
    private let label: () -> Content

    init(
        activeColor: Color? = nil,
        action: @escaping () -> Void,
        @ViewBuilder label: @escaping () -> Content,
    ) {
        self.activeColor = activeColor
        self.action = action
        self.label = label
    }

    private var shouldDim: Bool {
        !isEnabled || (!appearsActive && !isHovered)
    }

    var body: some View {
        Button(action: action) {
            Group {
                if let activeColor {
                    label().foregroundStyle(activeColor)
                } else {
                    label()
                }
            }
            .opacity(shouldDim ? 0.5 : 1)
        }
        .onHover { hovering in
            isHovered = hovering
        }
    }
}
