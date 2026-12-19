//
//  PresenterAlertModifier.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import SwiftUI

/// A button displayed by a presenter-driven alert.
struct PresenterAlertButton {
    let title: String
    let role: ButtonRole?
    let action: () -> Void

    init(
        title: String,
        role: ButtonRole? = nil,
        action: @escaping () -> Void = { },
    ) {
        self.title = title
        self.role = role
        self.action = action
    }
}

/// Generic alert driven by a presenter's `isPresented` state, with configurable buttons.
struct PresenterAlertModifier: ViewModifier {
    @Binding var isPresented: Bool
    let title: String
    let message: String
    let buttons: [PresenterAlertButton]

    func body(content: Content) -> some View {
        content
            .alert(
                title,
                isPresented: $isPresented,
            ) {
                ForEach(buttons.indices, id: \.self) { index in
                    let button = buttons[index]
                    Button(button.title, role: button.role, action: button.action)
                }
            } message: {
                Text(message)
            }
    }
}

extension View {
    func presenterAlert(
        isPresented: Binding<Bool>,
        title: String,
        message: String,
        buttons: [PresenterAlertButton],
    ) -> some View {
        modifier(
            PresenterAlertModifier(
                isPresented: isPresented,
                title: title,
                message: message,
                buttons: buttons,
            ),
        )
    }
}
