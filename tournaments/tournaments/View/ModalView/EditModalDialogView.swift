//
//  EditModalDialogView.swift
//  tournaments
//
//  Created by Lukas Sarocky on 17.08.2024.
//

import SwiftUI

/// Match, and the leg of it, whose score is being entered.
struct ScoreTarget: Identifiable {
    let id = UUID()
    let match: TournamentMatch
    var leg = 0
    /// Knockout matches without a second leg cannot end in a draw.
    var requiresWinner = false
}

struct EditModalDialogView: View {
    private struct TennisSet: Identifiable {
        let id = UUID()
        var first = 0
        var second = 0
    }

    @Environment(\.dismiss) private var dismiss
    private let target: ScoreTarget
    private let isTennis: Bool
    private let onSave: (TournamentMatch, Int, Int, String, Int, Bool) -> Void
    @State private var player1Score: Int
    @State private var player2Score: Int
    @State private var sets: [TennisSet]

    init(target: ScoreTarget, isTennis: Bool, onSave: @escaping (TournamentMatch, Int, Int, String, Int, Bool) -> Void) {
        self.target = target
        self.isTennis = isTennis
        self.onSave = onSave
        let match = target.match
        _player1Score = State(initialValue: target.leg == 1 ? match.player1ScoreRematch : match.player1Score)
        _player2Score = State(initialValue: target.leg == 1 ? match.player2ScoreRematch : match.player2Score)
        let saved = (match.setsString ?? "").split(separator: ";").compactMap { text -> TennisSet? in
            let games = text.split(separator: ":").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
            return games.count == 2 ? TennisSet(first: games[0], second: games[1]) : nil
        }
        _sets = State(initialValue: saved.isEmpty ? [TennisSet(), TennisSet()] : saved)
    }

    private var score: (first: Int, second: Int) {
        guard isTennis else { return (player1Score, player2Score) }
        return (sets.filter { $0.first > $0.second }.count, sets.filter { $0.second > $0.first }.count)
    }

    private var needsWinner: Bool {
        (target.requiresWinner || isTennis) && score.first == score.second
    }

    var body: some View {
        SheetScaffold(title: target.leg == 1 ? "Second leg" : "Enter score") {
            VStack(spacing: 28) {
                HStack(alignment: .top, spacing: 28) {
                    if isTennis {
                        ScoreHeading(player: target.match.player1, score: score.first, leads: score.first >= score.second)
                        ScoreHeading(player: target.match.player2, score: score.second, leads: score.second >= score.first)
                    } else {
                        ScoreControl(player: target.match.player1, score: $player1Score, leads: score.first >= score.second)
                        ScoreControl(player: target.match.player2, score: $player2Score, leads: score.second >= score.first)
                    }
                }

                if isTennis { setEditor }

                if needsWinner {
                    Text("This match needs a winner.").foregroundStyle(Theme.muted)
                }
                Button("Save score", action: save)
                    .buttonStyle(PrimaryButtonStyle(fullWidth: true))
                    .disabled(needsWinner)
            }
        }
    }

    private var setEditor: some View {
        VStack(spacing: 10) {
            ForEach($sets) { $set in
                let number = (sets.firstIndex { $0.id == set.id } ?? 0) + 1
                HStack {
                    games($set.first, label: "Set \(number), \(target.match.player1?.name ?? "")")
                    Text("Set \(number)").font(.headline).frame(maxWidth: .infinity)
                    games($set.second, label: "Set \(number), \(target.match.player2?.name ?? "")")
                }
            }
            HStack(spacing: 12) {
                Button("Remove set", systemImage: "minus") { sets.removeLast() }
                    .disabled(sets.count < 2)
                Button("Add set", systemImage: "plus") { sets.append(TennisSet()) }
                    .disabled(sets.count >= 5)
            }
            .buttonStyle(SecondaryButtonStyle(fullWidth: true))
        }
        .card(padding: 16)
    }

    private func games(_ value: Binding<Int>, label: String) -> some View {
        Picker(label, selection: value) {
            ForEach(0...max(20, value.wrappedValue), id: \.self) { Text("\($0)").tag($0) }
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .frame(minWidth: 90, minHeight: 48)
        .background(Theme.raised, in: RoundedRectangle(cornerRadius: 10))
        .accessibilityLabel(label)
    }

    private func save() {
        // Sets left at 0:0 were not played.
        let setsString = isTennis
            ? sets.filter { $0.first != 0 || $0.second != 0 }.map { "\($0.first):\($0.second)" }.joined(separator: ";")
            : (target.match.setsString ?? "")
        onSave(target.match, score.first, score.second, setsString, target.leg, target.requiresWinner)
        dismiss()
    }
}

/// Player with a large score.
struct ScoreHeading: View {
    let player: Player?
    let score: Int
    var leads = true

    var body: some View {
        VStack(spacing: 10) {
            PlayerAvatar(name: player?.name ?? "", photoData: player?.photoData, size: 72)
            Text(player?.name ?? "TBD")
                .font(.title3.bold())
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(minHeight: 30)
            Text("\(score)")
                .font(.display(120))
                .foregroundStyle(leads ? .white : Theme.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Large score with plus and minus buttons.
struct ScoreControl: View {
    let player: Player?
    @Binding var score: Int
    var leads = true

    var body: some View {
        VStack(spacing: 12) {
            ScoreHeading(player: player, score: score, leads: leads)
            Button { score += 1 } label: {
                Image(systemName: "plus").font(.title.bold()).frame(minHeight: 72)
            }
            .buttonStyle(PrimaryButtonStyle(fullWidth: true))
            .accessibilityLabel("Add point, \(player?.name ?? "")")
            Button { score -= 1 } label: {
                Image(systemName: "minus").font(.title2.bold()).frame(minHeight: 52)
            }
            .buttonStyle(SecondaryButtonStyle(fullWidth: true))
            .disabled(score == 0)
            .accessibilityLabel("Remove point, \(player?.name ?? "")")
        }
    }
}
