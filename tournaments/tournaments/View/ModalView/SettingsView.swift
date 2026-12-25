//
//  SettingsView.swift
//  tournaments
//
//  Created by Lukas Sarocky on 10.08.2024.
//

import SwiftUI
import RealmSwift

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    private let settings: TournamentSettings
    @State private var winPoints: Int
    @State private var losePoints: Int
    @State private var drawPoints: Int

    init(settings: TournamentSettings) {
        self.settings = settings
        _winPoints = State(initialValue: settings.winPoints)
        _losePoints = State(initialValue: settings.losePoints)
        _drawPoints = State(initialValue: settings.drawPoints)
    }

    var body: some View {
        SheetScaffold(title: "Points for a match") {
            VStack(spacing: 20) {
                VStack(spacing: 0) {
                    row("Win", $winPoints)
                    Divider()
                    row("Draw", $drawPoints)
                    Divider()
                    row("Loss", $losePoints)
                }
                .card()
                Text("Used for results you enter from now on.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                Button("Save", action: save)
                    .buttonStyle(PrimaryButtonStyle(fullWidth: true))
            }
        }
    }

    private func row(_ title: String, _ value: Binding<Int>) -> some View {
        Stepper(value: value, in: 0...20) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                Text("\(value.wrappedValue)").font(.display(30)).padding(.trailing, 12)
            }
        }
        .frame(minHeight: 64)
    }

    private func save() {
        RealmManager.safeWrite(RealmManager.shared.realm, operation: "saveSettings") {
            settings.winPoints = winPoints
            settings.losePoints = losePoints
            settings.drawPoints = drawPoints
        }
        dismiss()
    }
}
