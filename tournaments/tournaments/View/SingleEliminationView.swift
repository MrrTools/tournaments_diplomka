//
//  SingleElimination.swift
//  tournaments
//
//  Created by Lukas Sarocky on 15.07.2024.

import SwiftUI
import RealmSwift

/// Screen of the tournaments that consist only of a bracket.
struct KnockoutView: View {
    @StateObject private var viewModel: TournamentGenerateModel
    @State private var scoreTarget: ScoreTarget?

    init(viewModel: @autoclosure @escaping () -> TournamentGenerateModel) {
        _viewModel = StateObject(wrappedValue: viewModel())
    }

    var body: some View {
        BracketView(viewModel: viewModel) { scoreTarget = $0 }
            .tournamentScreen(viewModel, scoreTarget: $scoreTarget)
    }
}

struct BracketView: View {
    private enum Part: Hashable { case winners, losers, finals }

    private struct Column {
        let title: String
        /// nil is a match whose players are not known yet
        let games: [TournamentMatch?]
    }

    @ObservedObject var viewModel: TournamentGenerateModel
    let onEdit: (ScoreTarget) -> Void
    @State private var part = Part.winners

    private let headerHeight: CGFloat = 44
    private let gap: CGFloat = 40

    private var tournament: Tournament { viewModel.tournament }
    private var isLoserBracket: Bool { tournament.type == "Loser Bracket" }

    var body: some View {
        VStack(spacing: 16) {
            if isLoserBracket {
                Picker("Bracket", selection: $part) {
                    Text("Winners").tag(Part.winners)
                    Text("Losers").tag(Part.losers)
                    Text("Final").tag(Part.finals)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 480)
            }
            GeometryReader { geometry in
                ScrollView([.horizontal, .vertical]) {
                    bracket(in: geometry.size)
                        .frame(minWidth: geometry.size.width, minHeight: geometry.size.height)
                }
            }
        }
    }

    // MARK: - Data

    private var columns: [Column] {
        if isLoserBracket {
            switch part {
            case .winners: return stage(0, titles: roundTitle)
            case .losers: return stage(-1) { round, _ in "Round \(round)" }
            case .finals:
                return [Column(title: "Grand final", games: viewModel.matches.filter { $0.groupIndex == -2 }),
                        Column(title: "Reset if needed", games: viewModel.matches.filter { $0.groupIndex == -3 })]
            }
        }
        // Matches of later rounds are created only when a winner reaches them, so the empty places are drawn as nil.
        // matchIndex runs from 1 through the whole bracket, round after round.
        let bracket = viewModel.matches.filter { $0.groupIndex == 0 && $0.matchIndex != 0 }
        let rounds = tournament.finalRound
        guard rounds > 0 else { return [] }
        var firstIndex = 1
        return (1...rounds).map { round in
            let count = 1 << (rounds - round)
            let games = (0..<count).map { slot in
                bracket.first { $0.fixturesRound == round && $0.matchIndex == firstIndex + slot }
            }
            firstIndex += count
            return Column(title: roundTitle(round, rounds), games: games)
        }
    }

    private func stage(_ groupIndex: Int, titles: (Int, Int) -> String) -> [Column] {
        let rounds = Dictionary(grouping: viewModel.matches.filter { $0.groupIndex == groupIndex }) { $0.fixturesRound }
        return rounds.keys.sorted().map { round in
            Column(title: titles(round, rounds.count),
                   games: (rounds[round] ?? []).sorted { $0.matchIndex < $1.matchIndex })
        }
    }

    private func roundTitle(_ round: Int, _ rounds: Int) -> String {
        switch rounds - round {
        case 0: return isLoserBracket ? "Winners final" : "Final"
        case 1: return "Semifinals"
        case 2: return "Quarterfinals"
        default: return "Round \(round)"
        }
    }

    private var champion: Player? {
        if isLoserBracket {
            guard let final = viewModel.matches.first(where: { $0.groupIndex == -2 }),
                  let winner = tournament.winner(of: final) else { return nil }
            if winner == final.player1 { return winner }
            return viewModel.matches.first { $0.groupIndex == -3 }.flatMap { tournament.winner(of: $0) }
        }
        return columns.last?.games.first.flatMap { $0 }.flatMap { tournament.winner(of: $0) }
    }

    // MARK: - Drawing

    private func bracket(in size: CGSize) -> some View {
        let columns = self.columns
        let hasFooter = tournament.sport == "Tennis" || columns.contains { column in
            column.games.contains { game in
                guard let game else { return false }
                return tournament.hasTwoLegs(game) || !(game.setsString ?? "").isEmpty
            }
        }
        let cardHeight: CGFloat = hasFooter ? 128 : 92
        let slots = CGFloat(columns.map { $0.games.count }.max() ?? 1)
        let contentHeight = max(slots * (cardHeight + 24), size.height - headerHeight - 8)
        let showsChampion = !isLoserBracket || part == .finals
        let columnCount = CGFloat(columns.count + (showsChampion ? 1 : 0))
        let cardWidth = min(280, max(size.width < 600 ? 160 : 144, (size.width - gap * (columnCount - 1)) / max(1, columnCount)))
        let step = cardWidth + gap

        func centerY(_ slot: Int, of count: Int) -> CGFloat {
            headerHeight + (CGFloat(slot) + 0.5) * contentHeight / CGFloat(max(1, count))
        }

        return ZStack(alignment: .topLeading) {
            ForEach(columns.indices.dropLast(), id: \.self) { index in
                connectors(from: columns[index].games, to: columns[index + 1].games.count,
                           x: CGFloat(index) * step + cardWidth, centerY: centerY)
            }
            ForEach(columns.indices, id: \.self) { index in
                let games = columns[index].games
                Text(columns[index].title)
                    .font(.headline)
                    .foregroundStyle(Theme.muted)
                    .frame(width: cardWidth, height: headerHeight, alignment: .topLeading)
                    .offset(x: CGFloat(index) * step)
                ForEach(games.indices, id: \.self) { slot in
                    BracketMatchCard(tournament: tournament, match: games[slot], hasFooter: hasFooter, onEdit: onEdit)
                        .frame(width: cardWidth, height: cardHeight)
                        .offset(x: CGFloat(index) * step, y: centerY(slot, of: games.count) - cardHeight / 2)
                }
            }
            if showsChampion {
                championView
                    .frame(width: cardWidth, height: 200)
                    .offset(x: CGFloat(columns.count) * step, y: centerY(0, of: 1) - 100)
            }
        }
        .frame(width: columnCount * step - gap, height: headerHeight + contentHeight, alignment: .topLeading)
    }

    private func connectors(from games: [TournamentMatch?], to nextCount: Int, x: CGFloat,
                            centerY: @escaping (Int, Int) -> CGFloat) -> some View {
        ForEach(games.indices, id: \.self) { slot in
            let target = min(nextCount - 1, slot * nextCount / games.count)
            let decided = games[slot].flatMap { tournament.winner(of: $0) } != nil
            Path { path in
                let start = centerY(slot, games.count)
                let end = centerY(target, nextCount)
                path.move(to: CGPoint(x: x, y: start))
                path.addLine(to: CGPoint(x: x + gap / 2, y: start))
                path.addLine(to: CGPoint(x: x + gap / 2, y: end))
                path.addLine(to: CGPoint(x: x + gap, y: end))
            }
            .stroke(decided ? Theme.accent : Theme.raised, lineWidth: 3)
        }
        .accessibilityHidden(true)
    }

    private var championView: some View {
        VStack(spacing: 12) {
            Image(systemName: "trophy.fill")
                .font(.system(size: 72))
                .foregroundStyle(champion == nil ? Theme.raised : Theme.accent)
            if let champion {
                Text(champion.name)
                    .font(.display(36))
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                    .multilineTextAlignment(.center)
                Text("Winner").foregroundStyle(Theme.muted)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityHidden(champion == nil)
    }
}

private struct BracketMatchCard: View {
    let tournament: Tournament
    let match: TournamentMatch?
    let hasFooter: Bool
    let onEdit: (ScoreTarget) -> Void

    private var twoLegs: Bool { match.map(tournament.hasTwoLegs) ?? false }
    private var canEdit: Bool { match?.player1 != nil && match?.player2 != nil }

    var body: some View {
        VStack(spacing: 0) {
            Button { edit(leg: 0) } label: {
                VStack(spacing: 2) {
                    row(match?.player1, first: match?.player1Score, second: match?.player1ScoreRematch)
                    row(match?.player2, first: match?.player2Score, second: match?.player2ScoreRematch)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!canEdit)
            if hasFooter { footer }
        }
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(isNext ? Theme.accent : Theme.line, lineWidth: isNext ? 2 : 1))
    }

    /// Both players are known and the match waits for a result.
    private var isNext: Bool {
        guard let match, canEdit else { return false }
        return tournament.winner(of: match) == nil
    }

    private func row(_ player: Player?, first: Int?, second: Int?) -> some View {
        let winner = match.flatMap { tournament.winner(of: $0) }
        let won = player != nil && winner == player
        return HStack(spacing: 10) {
            Text(player?.name ?? "TBD")
                .font(.headline.weight(won ? .heavy : .semibold))
                .foregroundStyle(player == nil || (winner != nil && !won) ? Theme.muted : .white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Spacer(minLength: 0)
            if match?.isPlayed == true, let first { Text("\(first)").font(.display(24)) }
            if twoLegs, match?.isRematchPlayed == true, let second { Text("\(second)").font(.display(24)) }
        }
        .padding(.horizontal, 14)
        .frame(height: 45)
        .background(won ? Theme.accent.opacity(0.55) : Theme.raised.opacity(0.5))
    }

    @ViewBuilder private var footer: some View {
        if twoLegs {
            HStack(spacing: 2) {
                legButton("1st leg", leg: 0, played: match?.isPlayed == true)
                legButton("2nd leg", leg: 1, played: match?.isRematchPlayed == true)
            }
        } else {
            Text((match?.setsString ?? "").split(separator: ";").joined(separator: "   "))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
        }
    }

    private func legButton(_ title: String, leg: Int, played: Bool) -> some View {
        Button { edit(leg: leg) } label: {
            Label(title, systemImage: played ? "checkmark" : "pencil")
                .font(.footnote.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!canEdit)
    }

    private func edit(leg: Int) {
        guard let match else { return }
        onEdit(ScoreTarget(match: match, leg: leg))
    }
}

extension Array {
    subscript(safe index: Index) -> Element? {
        return indices.contains(index) ? self[index] : nil
    }
}
