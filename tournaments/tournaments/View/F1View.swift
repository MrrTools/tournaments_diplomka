//
//  F1View.swift
//  tournaments
//
//  Created by Lukas Sarocky on 21.02.2025.
//

import SwiftUI

struct F1View: View {
    @StateObject private var viewModel: F1ViewModel

    init(viewModel: @autoclosure @escaping () -> F1ViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel())
    }

    var body: some View {
        TwoPane(leadingTitle: "Standings", trailingTitle: "Races") {
            F1StandingsView(viewModel: viewModel)
        } trailing: {
            RaceResultsView(viewModel: viewModel)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(.white)
        .background { TournamentBackgroundView(backgroundImageData: viewModel.tournament.backgroundImageData) }
        .navigationTitle(viewModel.tournament.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct F1StandingsView: View {
    private struct Entry {
        let name: String
        let detail: String
        let photo: Data?
        let points: Int
        let wins: Int
        let podiums: Int
        let fastestLaps: Int
    }

    @ObservedObject var viewModel: F1ViewModel
    @State private var showTeams = false

    private var entries: [Entry] {
        let all = showTeams
            ? viewModel.teamStandings.map {
                Entry(name: $0.teamName, detail: "", photo: nil, points: $0.totalPoints,
                      wins: $0.wins, podiums: $0.podiums, fastestLaps: $0.fastestLaps)
            }
            : viewModel.playerStandings.map {
                Entry(name: $0.player?.name ?? "TBD", detail: $0.player?.team ?? "", photo: $0.player?.photoData,
                      points: $0.totalPoints, wins: $0.wins, podiums: $0.podiums, fastestLaps: $0.fastestLaps)
            }
        return all.sorted { ($0.points, $0.wins, $0.fastestLaps) > ($1.points, $1.wins, $1.fastestLaps) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker("Standings", selection: $showTeams) {
                Text("Drivers").tag(false)
                Text("Teams").tag(true)
            }
            .pickerStyle(.segmented)
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
                        row(index + 1, entry)
                    }
                }
            }
            .refreshable { viewModel.loadStandings() }
        }
    }

    private func row(_ position: Int, _ entry: Entry) -> some View {
        HStack(spacing: 12) {
            Text("\(position)")
                .font(.display(28))
                .foregroundStyle(position == 1 ? .white : Theme.accent)
                .frame(width: 34, alignment: .leading)
            if !showTeams { PlayerAvatar(name: entry.name, photoData: entry.photo) }
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name).font(.headline).lineLimit(1).minimumScaleFactor(0.75)
                if !entry.detail.isEmpty {
                    Text(entry.detail).font(.subheadline).foregroundStyle(Theme.muted).lineLimit(1)
                }
                Text("Wins \(entry.wins), podiums \(entry.podiums), best laps \(entry.fastestLaps)")
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .accessibilityLabel("Wins \(entry.wins), podiums \(entry.podiums), fastest laps \(entry.fastestLaps)")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 0)
            Text("\(entry.points)").font(.display(30))
            Text("pts").font(.footnote).foregroundStyle(Theme.muted)
        }
        .padding(.vertical, 10)
        .frame(minHeight: 72)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }
}
