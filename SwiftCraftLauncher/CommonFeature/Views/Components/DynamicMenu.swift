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
            controller.showMenu(offset: controlSize.menuMetrics.popUpOffset)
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

    func showMenu(offset: CGFloat) {
        guard let menu, let anchorView, anchorView.window != nil else { return }
        onMenuOpen?()
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: anchorView.bounds.height + offset), in: anchorView)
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
        menu.font = controlSize.menuMetrics.font
        controller.menu = menu
        return view
    }

    func updateNSView(_ nsView: DynamicMenuAnchorView, context _: Context) {
        controller.anchorView = nsView
        controller.onMenuOpen = onMenuOpen
        controller.menu?.font = controlSize.menuMetrics.font
        controller.menu?.rootView = DynamicMenuContent(content: content)
    }
}

private extension ControlSize {
    /// AppKit menu font and pop-up offset (calibrated to SwiftUI's `Menu`).
    var menuMetrics: (font: NSFont, popUpOffset: CGFloat) {
        switch self {
        case .mini:
            (.systemFont(ofSize: NSFont.systemFontSize(for: .mini)), 5 + 6)
        case .small:
            (.systemFont(ofSize: NSFont.systemFontSize(for: .small)), 5 + 5)
        case .regular:
            (.systemFont(ofSize: NSFont.systemFontSize(for: .regular)), 5 + 5)
        case .large, .extraLarge:
            (.systemFont(ofSize: NSFont.systemFontSize(for: .large)), 5 + 7)
        @unknown default:
            (.systemFont(ofSize: NSFont.systemFontSize(for: .regular)), 5 + 5)
        }
    }
}
