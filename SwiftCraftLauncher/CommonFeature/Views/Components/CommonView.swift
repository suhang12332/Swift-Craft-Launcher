//
//  CommonView.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

@MainActor
func errorView(_ error: GlobalError) -> some View {
    ContentUnavailableView {
        Label(error.notificationTitle, systemImage: "exclamationmark.triangle")
    } description: {
        Text(error.localizedDescription)
    }
}

@MainActor
func emptyDropBackground() -> some View {
    RoundedRectangle(cornerRadius: 12)
        .fill(Color.gray.opacity(0.05))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(style: StrokeStyle(lineWidth: 1, dash: [5, 5]))
                .foregroundColor(.secondary.opacity(0.5)),
        )
}

@MainActor
func spacerView() -> some View {
    Spacer().frame(height: 20)
}

/// A view that displays descriptive text in a standard secondary style.
struct CommonDescriptionText: View {
    let text: String
    var width: CGFloat = 320

    var body: some View {
        Text(text)
            .foregroundStyle(.secondary)
            .font(.subheadline)
            .frame(width: width, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A row for configuring a directory path with choose and reset actions.
struct DirectorySettingRow<Accessory: View>: View {
    let path: String
    let description: String
    let onChoose: () -> Void
    let onReset: () -> Void
    let accessory: Accessory

    init(
        path: String,
        description: String,
        onChoose: @escaping () -> Void,
        onReset: @escaping () -> Void,
        @ViewBuilder content: () -> Accessory,
    ) {
        self.path = path
        self.description = description
        self.onChoose = onChoose
        self.onReset = onReset
        accessory = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Button(action: onChoose) {
                    PathBreadcrumbView(path: path)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.primary)
                .applyPointerHandIfAvailable()

                Button("common.reset".localized(), action: onReset)
                    .padding(.leading, 8)

                accessory
            }
            Text(description)
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
    }
}

extension DirectorySettingRow where Accessory == EmptyView {
    init(
        path: String,
        description: String,
        onChoose: @escaping () -> Void,
        onReset: @escaping () -> Void,
    ) {
        self.init(
            path: path,
            description: description,
            onChoose: onChoose,
            onReset: onReset,
        ) {
            EmptyView()
        }
    }
}

/// A breadcrumb-style path display with Finder-like icons.
struct PathBreadcrumbView: View {
    let path: String
    let maxVisible: Int = 3

    var body: some View {
        let components = path.split(separator: "/").map(String.init)
        let paths: [String] = {
            var result: [String] = []
            var current = path.hasPrefix("/") ? "/" : ""
            for comp in components {
                let separator = current == "/" ? "" : "/"
                current = "\(current)\(separator)\(comp)"
                result.append(current)
            }
            return result
        }()

        let count = components.count
        let showEllipsis = count > maxVisible
        let headCount = showEllipsis ? 1 : max(0, count - maxVisible)
        let tailCount = showEllipsis ? maxVisible - 1 : count
        let startTail = max(count - tailCount, headCount)

        func segmentView(idx: Int) -> some View {
            let icon: NSImage = {
                guard FileManager.default.fileExists(atPath: paths[idx]) else {
                    return NSWorkspace.shared.icon(for: .folder)
                }
                return NSWorkspace.shared.icon(forFile: paths[idx])
            }()
            return HStack(spacing: 2) {
                Image(nsImage: icon)
                    .resizable()
                    .frame(width: 16, height: 16)
                    .cornerRadius(3)
                Text(components[idx])
                    .font(.body)
            }
        }

        return HStack(spacing: 0) {
            ForEach(0 ..< headCount, id: \.self) { idx in
                if idx > 0 {
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .bold()
                        .foregroundColor(.primary)
                        .padding(.horizontal, 6)
                }
                segmentView(idx: idx)
            }
            if showEllipsis {
                if headCount > 0 {
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .bold()
                        .foregroundColor(.primary)
                        .padding(.horizontal, 6)
                }
                Text("…")
                    .font(.body)
                    .foregroundColor(.primary)
            }
            ForEach(startTail ..< count, id: \.self) { idx in
                if idx > headCount || (showEllipsis && idx == startTail) {
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .bold()
                        .foregroundColor(.primary)
                        .padding(.horizontal, 6)
                }
                segmentView(idx: idx)
            }
        }
    }
}

extension View {
    /// Removes the cached response for `url` when this view disappears.
    func removeURLCacheOnDisappear(for url: URL?) -> some View {
        onDisappear {
            guard let url else { return }
            URLCache.shared.removeCachedResponse(for: URLRequest(url: url))
        }
    }

    @ViewBuilder
    func applyReplaceTransition() -> some View {
        if #available(macOS 15.0, *) {
            contentTransition(.symbolEffect(.replace.magic(fallback: .offUp.byLayer), options: .nonRepeating))
        } else {
            contentTransition(.symbolEffect(.replace.offUp.byLayer, options: .nonRepeating))
        }
    }

    @ViewBuilder
    func applyPointerHandIfAvailable() -> some View {
        if #available(macOS 15.0, *) {
            pointerStyle(.link)
        } else {
            self
        }
    }
}

extension Scene {
    func applyRestorationBehaviorDisabled() -> some Scene {
        if #available(macOS 15.0, *) {
            return restorationBehavior(.disabled)
        } else {
            return self
        }
    }
}
