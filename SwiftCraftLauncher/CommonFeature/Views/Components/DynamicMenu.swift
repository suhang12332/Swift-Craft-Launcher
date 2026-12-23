//
//  DynamicMenu.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

// A SwiftUI-style menu backed by NSHostingMenu that keeps its content in sync while open.
import AppKit
import SwiftUI

/// A menu that presents SwiftUI content through `NSHostingMenu` and refreshes the open menu
/// whenever SwiftUI state changes, instead of waiting for the menu to close.
struct DynamicMenu<Label: View, Content: View>: View {
    private let onMenuOpen: () -> Void
    private let content: () -> Content
    private let label: () -> Label

    @Environment(\.controlSize)
    private var controlSize
    @State private var controller: DynamicMenuController<Content>

    init(
        onMenuOpen: @escaping () -> Void = { },
        @ViewBuilder content: @escaping () -> Content,
        @ViewBuilder label: @escaping () -> Label,
    ) {
        self.onMenuOpen = onMenuOpen
        self.content = content
        self.label = label
        _controller = State(initialValue: DynamicMenuController<Content>())
    }

    var body: some View {
        Button {
            controller.showMenu()
        } label: {
            label()
        }
        .background(
            DynamicMenuAnchor(
                controller: controller,
                controlSize: controlSize,
                content: content,
                onMenuOpen: onMenuOpen,
            )
            .allowsHitTesting(false),
        )
    }
}

extension DynamicMenu where Label == Text {
    init(
        _ title: String,
        onMenuOpen: @escaping () -> Void = { },
        @ViewBuilder content: @escaping () -> Content,
    ) {
        self.init(onMenuOpen: onMenuOpen, content: content) {
            Text(title)
        }
    }
}

private struct DynamicMenuContent<Content: View>: View {
    let content: () -> Content

    var body: some View {
        content()
            .labelStyle(.titleOnly)
    }
}

@MainActor
private final class DynamicMenuController<Content: View> {
    var anchorView: NSView?
    var menu: NSHostingMenu<DynamicMenuContent<Content>>?
    var onMenuOpen: (() -> Void)?

    func showMenu() {
        guard let menu, let anchorView, anchorView.window != nil else { return }
        onMenuOpen?()
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: anchorView.bounds.height + 10), in: anchorView)
    }
}

private final class DynamicMenuAnchorView: NSView {
    override var isFlipped: Bool { true }
}

private struct DynamicMenuAnchor<Content: View>: NSViewRepresentable {
    let controller: DynamicMenuController<Content>
    let controlSize: ControlSize
    let content: () -> Content
    let onMenuOpen: () -> Void

    func makeNSView(context _: Context) -> DynamicMenuAnchorView {
        let view = DynamicMenuAnchorView()
        controller.anchorView = view
        controller.onMenuOpen = onMenuOpen

        let menu = NSHostingMenu(
            rootView: DynamicMenuContent(content: content),
        )
        menu.autoenablesItems = false
        menu.font = controlSize.menuFont
        controller.menu = menu
        return view
    }

    func updateNSView(_ nsView: DynamicMenuAnchorView, context _: Context) {
        controller.anchorView = nsView
        controller.onMenuOpen = onMenuOpen
        controller.menu?.font = controlSize.menuFont
        controller.menu?.rootView = DynamicMenuContent(content: content)
    }
}

private extension ControlSize {
    /// AppKit menu metrics are driven by `NSMenu.font`; `NSHostingMenu` does not inherit
    /// SwiftUI's `controlSize` for menu item sizing.
    var menuFont: NSFont {
        switch self {
        case .mini:
            .systemFont(ofSize: NSFont.systemFontSize(for: NSControl.ControlSize.mini))
        case .small:
            .systemFont(ofSize: NSFont.systemFontSize(for: NSControl.ControlSize.small))
        case .regular:
            .systemFont(ofSize: NSFont.systemFontSize(for: NSControl.ControlSize.regular))
        case .large, .extraLarge:
            .systemFont(ofSize: NSFont.systemFontSize(for: NSControl.ControlSize.large))
        @unknown default:
            .systemFont(ofSize: NSFont.systemFontSize)
        }
    }
}
