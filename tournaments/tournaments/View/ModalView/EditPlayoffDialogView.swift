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
    let tournament: Tournament
    let match: TournamentMatch
    let onSave: (MatchResult) -> Void
    @State private var player1Score = 0
    @State private var player2Score = 0
    @State private var date = Date()
    @State private var confirmsLostResults = false

    private var winsNeeded: Int { (tournament.playOFFMatches ?? 3) / 2 + 1 }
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
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                        .font(.headline)
                        .card(padding: 16)
                    Button("Save match", action: save)
                        .buttonStyle(PrimaryButtonStyle(fullWidth: true))
                        .disabled(player1Score == player2Score)
                }
                if let shorter = MatchResult.removingLastMatch(from: match) {
                    Button("Remove last match", systemImage: "arrow.uturn.backward") {
                        if tournament.clearsLaterResults(match, saving: shorter) {
                            confirmsLostResults = true
                        } else {
                            removeLastMatch()
                        }
                    }
                    .buttonStyle(SecondaryButtonStyle(fullWidth: true))
                }
            }
        }
        .lostResultsAlert(isPresented: $confirmsLostResults, onConfirm: removeLastMatch)
    }

    private func removeLastMatch() {
        guard let shorter = MatchResult.removingLastMatch(from: match) else { return }
        onSave(shorter)
        dismiss()
    }

    private func save() {
        let results = (match.setsString ?? "") + "\(player1Score):\(player2Score);"
        onSave(MatchResult(
            score1: match.player1Score + (player1Score > player2Score ? 1 : 0),
            score2: match.player2Score + (player2Score > player1Score ? 1 : 0),
            sets: results,
            date: date
        ))
        dismiss()
    }
}
