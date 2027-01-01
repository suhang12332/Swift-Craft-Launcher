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

    private var foregroundColor: Color? {
        if !isEnabled {
            return activeColor?.opacity(0.5)
        }
        if !appearsActive && !isHovered {
            return (activeColor ?? .secondary).opacity(0.5)
        }
        return activeColor
    }

    var body: some View {
        Button(action: action) {
            if let foregroundColor {
                label().foregroundStyle(foregroundColor)
            } else {
                label()
            }
        }
        .onHover { hovering in
            isHovered = hovering
        }
    }
}
