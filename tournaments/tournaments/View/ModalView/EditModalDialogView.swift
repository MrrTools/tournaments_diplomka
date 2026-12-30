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
}

struct EditModalDialogView: View {
    private struct TennisSet: Identifiable {
        let id = UUID()
        var first = 0
        var second = 0
    }

    @Environment(\.dismiss) private var dismiss
    private let tournament: Tournament
    private let target: ScoreTarget
    private let onSave: (MatchResult) -> Void
    @State private var player1Score: Int
    @State private var player2Score: Int
    @State private var sets: [TennisSet]
    @State private var date: Date
    /// Player (1 or 2) who advances from a level match, 0 until one is chosen.
    @State private var tiebreakWinner: Int
    @State private var confirmsLostResults = false

    init(tournament: Tournament, target: ScoreTarget, onSave: @escaping (MatchResult) -> Void) {
        self.tournament = tournament
        self.target = target
        self.onSave = onSave
        let match = target.match
        _player1Score = State(initialValue: target.leg == 1 ? match.player1ScoreRematch : match.player1Score)
        _player2Score = State(initialValue: target.leg == 1 ? match.player2ScoreRematch : match.player2Score)
        let saved = (match.setsString ?? "").split(separator: ";").compactMap { text -> TennisSet? in
            let games = text.split(separator: ":").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
            return games.count == 2 ? TennisSet(first: games[0], second: games[1]) : nil
        }
        _sets = State(initialValue: saved.isEmpty ? [TennisSet(), TennisSet()] : saved)
        let savedDate = target.leg == 1 ? match.rematchDate : (match.isPlayed ? match.matchDate : nil)
        _date = State(initialValue: savedDate ?? Date())
        _tiebreakWinner = State(initialValue: match.tiebreakWinner)
    }

    private var isTennis: Bool { tournament.sport == "Tennis" }

    private var score: (first: Int, second: Int) {
        guard isTennis else { return (player1Score, player2Score) }
        return (sets.filter { $0.first > $0.second }.count, sets.filter { $0.second > $0.first }.count)
    }

    private var result: MatchResult {
        // Sets left at 0:0 were not played.
        let setsString = isTennis
            ? sets.filter { $0.first != 0 || $0.second != 0 }.map { "\($0.first):\($0.second)" }.joined(separator: ";")
            : (target.match.setsString ?? "")
        var result = MatchResult(score1: score.first, score2: score.second, sets: setsString, leg: target.leg, date: date)
        if needsTiebreak(result) { result.tiebreakWinner = tiebreakWinner }
        return result
    }

    private func needsTiebreak(_ result: MatchResult) -> Bool {
        !isTennis && tournament.needsTiebreak(target.match, after: result)
    }

    private var canSave: Bool {
        if isTennis { return score.first != score.second }
        return !needsTiebreak(result) || result.tiebreakWinner != 0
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

                if isTennis && !canSave {
                    Text("This match needs a winner.").foregroundStyle(Theme.muted)
                }
                if needsTiebreak(result) { tiebreakPicker }
                DatePicker("Date", selection: $date, displayedComponents: .date)
                    .font(.headline)
                    .card(padding: 16)
                Button("Save score", action: save)
                    .buttonStyle(PrimaryButtonStyle(fullWidth: true))
                    .disabled(!canSave)
            }
        }
        .lostResultsAlert(isPresented: $confirmsLostResults, onConfirm: commit)
    }

    private var tiebreakPicker: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("The score is level. Who advances?").font(.headline)
            Text("For example after extra time or penalties.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
            Picker("Who advances", selection: $tiebreakWinner) {
                Text(target.match.player1?.name ?? "TBD").tag(1)
                Text(target.match.player2?.name ?? "TBD").tag(2)
            }
            .pickerStyle(.segmented)
        }
        .card(padding: 16)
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
            .lineLimit(1)
            .minimumScaleFactor(0.7)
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
        if tournament.clearsLaterResults(target.match, saving: result) {
            confirmsLostResults = true
        } else {
            commit()
        }
    }

    private func commit() {
        onSave(result)
        dismiss()
    }
}

extension View {
    /// Asks before a corrected result erases matches that were already played.
    func lostResultsAlert(isPresented: Binding<Bool>, onConfirm: @escaping () -> Void) -> some View {
        alert("Later results will be erased", isPresented: isPresented) {
            Button("Save and erase", role: .destructive, action: onConfirm)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This change sends a different player forward, so the later matches it affects have to be played again.")
        }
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
