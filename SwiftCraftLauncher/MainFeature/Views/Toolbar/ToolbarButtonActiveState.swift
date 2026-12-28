//
//  ToolbarButtonActiveState.swift
//  MainFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// A toolbar button whose active / inactive / hover appearance is resolved
/// explicitly to match AppKit-backed toolbar items.
///
/// `Menu` items are backed by AppKit and dim automatically when the window
/// loses key status. SwiftUI `Button` items hosted in a toolbar keep their
/// label's foreground style and do not refresh reliably on focus changes, so
/// the label color is resolved from `appearsActive`.
///
/// The foreground style is applied inside the label because the native
/// toolbar button style applies its own style to the label, which overrides a
/// `foregroundStyle` placed on the button. Because an explicit foreground
/// style also opts out of the system's rollover feedback, an inactive window's
/// icons resolve back to the active color while hovered. Hover is tracked on
/// the `Button` so it covers the full button frame (including padding) rather
/// than only the label bounds.
///
/// Keeping both layers in one view gives toolbar buttons a single entry point
/// while preserving the native button wrapper and layout.
struct ToolbarButton<Content: View>: View {
    @Environment(\.appearsActive)
    private var appearsActive
    @Environment(\.isEnabled)
    private var isEnabled
    @State private var isHovered = false

    private let activeColor: Color
    private let action: () -> Void
    private let label: () -> Content

    init(
        activeColor: Color = .secondary,
        action: @escaping () -> Void,
        @ViewBuilder label: @escaping () -> Content,
    ) {
        self.activeColor = activeColor
        self.action = action
        self.label = label
    }

    private var color: Color {
        if !isEnabled || (!appearsActive && !isHovered) {
            return activeColor.opacity(0.5)
        }
        return activeColor
    }

    var body: some View {
        Button(action: action) {
            label()
                .foregroundStyle(color)
        }
        .onHover { hovering in
            isHovered = hovering
        }
    }
}
