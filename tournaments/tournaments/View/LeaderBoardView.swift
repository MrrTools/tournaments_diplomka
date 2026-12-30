//
//  LeaderBoardView.swift
//  tournaments
//
//  Created by Lukas Sarocky on 10.02.2025.
//

import SwiftUI

struct LeaderBoardView: View {
    var table: [TournamentTable]
    @ObservedObject var viewModel: TournamentGenerateModel
    /// Number of players that advance. A line is drawn under the last of them.
    var advancing: Int?
    @State private var width: CGFloat = 0

    /// Wins, draws and losses go under the name, so that the name stays readable.
    private var isNarrow: Bool { width < 420 }

    var sortedTable: [TournamentTable] {
        return table.sorted {
            if $0.points != $1.points {
                return $0.points > $1.points
            } else if $0.scoreDifference != $1.scoreDifference {
                return $0.scoreDifference > $1.scoreDifference
            } else if $0.goalsScored != $1.goalsScored {
                return $0.goalsScored > $1.goalsScored
            } else {
                return $0.goalsConceded < $1.goalsConceded
            }
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                header
                ForEach(Array(sortedTable.enumerated()), id: \.element._id) { index, entry in
                    row(index + 1, entry)
                }
            }
            if advancing != nil {
                Text("Players above the purple line advance.")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 12)
            }
        }
        .refreshable { viewModel.loadTable() }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private var header: some View {
        HStack(spacing: 6) {
            Text("#").frame(width: 26, alignment: .leading)
            Text("Player").frame(maxWidth: .infinity, alignment: .leading)
            if !isNarrow {
                Text("W").frame(width: 26)
                Text("D").frame(width: 26)
                Text("L").frame(width: 26)
            }
            Text("Score").frame(width: 54)
            Text("Pts").frame(width: 40, alignment: .trailing)
        }
        .font(.footnote)
        .foregroundStyle(Theme.muted)
        .padding(.bottom, 8)
        .accessibilityHidden(true)
    }

    private func row(_ position: Int, _ entry: TournamentTable) -> some View {
        let name = entry.player?.name ?? "TBD"
        let advances = position <= (advancing ?? 0)
        return HStack(spacing: 6) {
            Text("\(position)")
                .fontWeight(.bold)
                .foregroundStyle(advances ? Theme.accent : Theme.muted)
                .frame(width: 26, alignment: .leading)
            HStack(spacing: 10) {
                PlayerAvatar(name: name, photoData: entry.player?.photoData, size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(.headline).minimumScaleFactor(0.75)
                    if isNarrow {
                        Text("\(entry.wins) W  \(entry.draws) D  \(entry.losses) L")
                            .font(.footnote)
                            .foregroundStyle(Theme.muted)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !isNarrow {
                Text("\(entry.wins)").frame(width: 26)
                Text("\(entry.draws)").frame(width: 26)
                Text("\(entry.losses)").frame(width: 26)
            }
            Text("\(entry.goalsScored):\(entry.goalsConceded)").frame(width: 54)
            Text("\(entry.points)")
                .font(.display(26))
                .frame(width: 40, alignment: .trailing)
        }
        .monospacedDigit()
        .lineLimit(1)
        .frame(minHeight: 58)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(position == advancing ? Theme.accent : Theme.line)
                .frame(height: position == advancing ? 3 : 1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(position). \(name), \(entry.points) points, \(entry.wins) wins, \(entry.draws) draws, \(entry.losses) losses, score \(entry.goalsScored) to \(entry.goalsConceded)")
    }
}
