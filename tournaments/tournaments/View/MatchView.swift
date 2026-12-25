//  MatchView.swift
//  tournaments
//
//  Created by Lukas Sarocky on 15.07.2024.
//

import SwiftUI

/// Matches of a league or a group, one round at a time.
struct MatchesView: View {
    @ObservedObject var viewModel: TournamentGenerateModel
    let matches: [TournamentMatch]
    let onEdit: (TournamentMatch) -> Void

    private var rounds: [Int] {
        Set(matches.map { $0.fixturesRound }).sorted()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ChipBar(items: rounds.map { ($0, "Round \($0)") }, selection: $viewModel.selectedRound)
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(matches.filter { $0.fixturesRound == viewModel.selectedRound }, id: \._id) { match in
                        Button { onEdit(match) } label: { row(match) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
        .onAppear(perform: showCurrentRound)
    }

    /// Opens the first round that still has a match to play.
    private func showCurrentRound() {
        let open = matches.filter { !$0.isPlayed }.map { $0.fixturesRound }.min()
        if let round = open ?? rounds.last { viewModel.selectedRound = round }
    }

    private func row(_ match: TournamentMatch) -> some View {
        let firstWon = match.isPlayed && match.player1Score > match.player2Score
        let secondWon = match.isPlayed && match.player2Score > match.player1Score
        return HStack(spacing: 12) {
            name(match.player1, won: firstWon, dimmed: secondWon)
                .frame(maxWidth: .infinity, alignment: .trailing)
            Group {
                if match.isPlayed {
                    VStack(spacing: 2) {
                        Text("\(match.player1Score) : \(match.player2Score)").font(.display(28))
                        Text(match.matchDate, format: .dateTime.day().month())
                            .font(.caption)
                            .foregroundStyle(Theme.muted)
                    }
                } else {
                    Text("Enter score")
                        .font(.subheadline.bold())
                        .padding(.horizontal, 14)
                        .frame(minHeight: 40)
                        .background(Theme.accent, in: RoundedRectangle(cornerRadius: 10))
                }
            }
            .fixedSize()
            name(match.player2, won: secondWon, dimmed: firstWon)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 66)
        .background(Theme.raised.opacity(0.6), in: RoundedRectangle(cornerRadius: 12))
        .contentShape(RoundedRectangle(cornerRadius: 12))
    }

    private func name(_ player: Player?, won: Bool, dimmed: Bool) -> some View {
        Text(player?.name ?? "TBD")
            .font(.headline.weight(won ? .heavy : .semibold))
            .foregroundStyle(dimmed ? Theme.muted : .white)
            .lineLimit(2)
            .minimumScaleFactor(0.75)
    }
}
