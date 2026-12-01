//
//  ModrinthDetailCardSkeletonView.swift
//  ResourceFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// A skeleton placeholder for loading Modrinth list cards.
private struct ModrinthDetailCardSkeletonView: View {
    let showsTags: Bool

    var body: some View {
        ModrinthDetailCardLayout(
            icon: { ModrinthDetailCardPlaceholderIcon() },
            title: { titlePlaceholder },
            description: { descriptionPlaceholder },
            tags: {
                if showsTags {
                    tagsPlaceholder
                }
            },
            trailing: { trailingPlaceholder },
        )
        .redacted(reason: .placeholder)
    }

    private var titlePlaceholder: some View {
        HStack(spacing: 4) {
            Text(skeletonTitle)
                .font(.headline)
                .lineLimit(1)
            Text("by \(skeletonAuthor)")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
    }

    private var descriptionPlaceholder: some View {
        Text(skeletonDescription)
            .font(.subheadline)
            .lineLimit(ModrinthConstants.UIConstants.descriptionLineLimit)
            .foregroundColor(.secondary)
    }

    private var tagsPlaceholder: some View {
        HStack(spacing: ModrinthConstants.UIConstants.spacing) {
            ForEach(skeletonTags.indices, id: \.self) { index in
                ModrinthDetailCardTagView(text: skeletonTags[index])
            }
        }
    }

    private var trailingPlaceholder: some View {
        VStack(alignment: .trailing, spacing: ModrinthConstants.UIConstants.spacing) {
            ModrinthDetailCardInfoRowView(icon: "arrow.down.circle", text: skeletonDownloads)
            ModrinthDetailCardInfoRowView(icon: "star", text: skeletonFollows)
            Button(action: { }, label: {
                Text("resource.add".localized())
            })
            .buttonStyle(.borderedProminent)
            .tint(.accentColor)
            .font(.caption2)
            .controlSize(.small)
            .disabled(true)
        }
    }
}

private func placeholder(lengthRange: ClosedRange<Int>) -> String {
    String(repeating: " ", count: Int.random(in: lengthRange))
}

private extension ModrinthDetailCardSkeletonView {
    var skeletonDescription: String {
        placeholder(lengthRange: 50 ... 90)
    }

    var skeletonTitle: String { placeholder(lengthRange: 8 ... 18) }
    var skeletonAuthor: String { placeholder(lengthRange: 6 ... 14) }

    private var skeletonTags: [String] {
        [
            placeholder(lengthRange: 6 ... 12),
            placeholder(lengthRange: 4 ... 10),
            placeholder(lengthRange: 5 ... 11),
        ]
    }

    var skeletonDownloads: String { placeholder(lengthRange: 4 ... 8) }
    var skeletonFollows: String { placeholder(lengthRange: 3 ... 7) }
}

/// A list of skeleton rows for loading state.
struct ModrinthDetailListSkeletonRows: View {
    let count: Int
    let showsTags: Bool

    init(
        count: Int = ModrinthConstants.UIConstants.skeletonPlaceholderCount,
        showsTags: Bool = true,
    ) {
        self.count = count
        self.showsTags = showsTags
    }

    var body: some View {
        ForEach(0 ..< count, id: \.self) { _ in
            ModrinthDetailCardSkeletonView(showsTags: showsTags)
                .padding(.vertical, ModrinthConstants.UIConstants.verticalPadding)
                .listRowInsets(EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8))
                .listRowSeparator(.hidden)
        }
    }
}
