//
//  AppIconView.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// Displays the application icon.
struct AppIconView: View {
    var body: some View {
        if let appIcon = NSApplication.shared.applicationIconImage ?? NSImage(named: "AppIcon") {
            Image(nsImage: appIcon)
                .resizable()
                .scaledToFit()
                .frame(width: 64, height: 64)
        }
    }
}
