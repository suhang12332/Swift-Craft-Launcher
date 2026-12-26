//
//  GameNameInputView.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

// A text field for entering a game name with duplicate validation.
import SwiftUI

struct GameNameInputView: View {
    @Binding var gameName: String
    @Binding var isGameNameDuplicate: Bool
    @State private var showErrorPopover: Bool = false
    let isDisabled: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("game.form.name".localized())
                .font(.headline)
            TextField(
                "game.form.name.placeholder".localized(),
                text: $gameName,
            )
            .textFieldStyle(.roundedBorder)
            .focusEffectDisabled()
            .disabled(isDisabled)
            .popover(isPresented: $showErrorPopover, arrowEdge: .trailing) {
                if isGameNameDuplicate {
                    Text("game.form.name.duplicate".localized())
                        .padding()
                        .presentationCompactAdaptation(.popover)
                }
            }
            .onChange(of: gameName) { _, newName in
                Task {
                    await checkDuplicateName(newName)
                }
            }
        }
    }

    private func checkDuplicateName(_ newName: String) async {
        // Trim first: the installation creates profiles/<trimmed name>, so checking
        // the raw input would miss an existing instance and let it be overwritten.
        let isDuplicate = await GameInstaller.isGameNameTaken(
            newName.trimmingCharacters(in: .whitespacesAndNewlines),
        )
        guard newName == gameName else { return }
        if isDuplicate != isGameNameDuplicate {
            isGameNameDuplicate = isDuplicate
        }
        showErrorPopover = isDuplicate
    }
}
