//
//  EditPlayoffDialogView.swift
//  tournaments
//
//  Created by Lukas Sarocky on 23.02.2025.
//

import SwiftUI

/// Adds the result of one match to a playoff series.
struct EditPlayoffDialogView: View {
    @Environment(\.dismiss) private var dismiss
    let match: TournamentMatch
    /// Length of the series, for example 3, 5 or 7.
    let playOffMatches: Int
    let onSave: (TournamentMatch, Int, Int, String, Int, Bool) -> Void
    @State private var player1Score = 0
    @State private var player2Score = 0

    private var winsNeeded: Int { playOffMatches / 2 + 1 }
    private var isDecided: Bool { max(match.player1Score, match.player2Score) >= winsNeeded }

    var body: some View {
        SheetScaffold(title: isDecided ? "Series result" : "Add match to the series") {
            VStack(spacing: 26) {
                VStack(spacing: 6) {
                    Text("Series \(match.player1Score) : \(match.player2Score)").font(.display(34))
                    Text("First to \(winsNeeded) wins the series").foregroundStyle(Theme.muted)
                    if let results = match.setsString, !results.isEmpty {
                        Text(results.split(separator: ";").joined(separator: "   ")).font(.headline)
                    }
                }

                if isDecided {
                    HStack(alignment: .top, spacing: 28) {
                        ScoreHeading(player: match.player1, score: match.player1Score, leads: match.player1Score > match.player2Score)
                        ScoreHeading(player: match.player2, score: match.player2Score, leads: match.player2Score > match.player1Score)
                    }
                } else {
                    HStack(alignment: .top, spacing: 28) {
                        ScoreControl(player: match.player1, score: $player1Score, leads: player1Score >= player2Score)
                        ScoreControl(player: match.player2, score: $player2Score, leads: player2Score >= player1Score)
                    }
                    Button("Save match", action: save)
                        .buttonStyle(PrimaryButtonStyle(fullWidth: true))
                        .disabled(player1Score == player2Score)
                }
            }
        }
    }

    private func save() {
        let results = (match.setsString ?? "") + "\(player1Score):\(player2Score);"
        onSave(match,
               match.player1Score + (player1Score > player2Score ? 1 : 0),
               match.player2Score + (player2Score > player1Score ? 1 : 0),
               results, 0, false)
        dismiss()
    }
}
