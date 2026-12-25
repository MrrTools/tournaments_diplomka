//
//  RoudRobinView.swift
//  tournaments
//
//  Created by Lukas Sarocky on 29.07.2024.
//

import SwiftUI
import RealmSwift

struct RoundRobinView: View {
    @StateObject private var viewModel: TournamentGenerateModel
    @State private var scoreTarget: ScoreTarget?
    @State private var showSettings = false

    init(viewModel: @autoclosure @escaping () -> TournamentGenerateModel) {
        _viewModel = StateObject(wrappedValue: viewModel())
    }

    var body: some View {
        TwoPane(leadingTitle: "Table", trailingTitle: "Matches") {
            LeaderBoardView(table: viewModel.table, viewModel: viewModel)
        } trailing: {
            MatchesView(viewModel: viewModel, matches: viewModel.matches) {
                scoreTarget = ScoreTarget(match: $0)
            }
        }
        .tournamentScreen(viewModel.tournament, scoreTarget: $scoreTarget, showSettings: $showSettings,
                          onSave: viewModel.updateMatchScore)
    }
}

extension View {
    /// Title, background picture and the sheets shared by all tournament screens.
    func tournamentScreen(
        _ tournament: Tournament,
        scoreTarget: Binding<ScoreTarget?>,
        showSettings: Binding<Bool>? = nil,
        onSave: @escaping (TournamentMatch, Int, Int, String, Int, Bool) -> Void
    ) -> some View {
        self
            .padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .foregroundStyle(.white)
            .background { TournamentBackgroundView(backgroundImageData: tournament.backgroundImageData) }
            .navigationTitle(tournament.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let showSettings {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Points settings", systemImage: "gearshape.fill") { showSettings.wrappedValue = true }
                    }
                }
            }
            .sheet(isPresented: showSettings ?? .constant(false)) {
                if let settings = tournament.settings.first {
                    SettingsView(settings: settings)
                }
            }
            .sheet(item: scoreTarget) { target in
                if tournament.type == "Playoff" {
                    EditPlayoffDialogView(match: target.match, playOffMatches: tournament.playOFFMatches ?? 3, onSave: onSave)
                } else {
                    EditModalDialogView(target: target, isTennis: tournament.sport == "Tennis", onSave: onSave)
                }
            }
    }
}
