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
        .tournamentScreen(viewModel, scoreTarget: $scoreTarget, showSettings: $showSettings)
    }
}

extension View {
    /// Title, background picture and the sheets shared by all tournament screens.
    func tournamentScreen(
        _ viewModel: TournamentGenerateModel,
        scoreTarget: Binding<ScoreTarget?>,
        showSettings: Binding<Bool>? = nil
    ) -> some View {
        let tournament = viewModel.tournament
        return self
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
                    SettingsView(settings: settings, onSave: viewModel.savePoints)
                }
            }
            .sheet(item: scoreTarget) { target in
                if tournament.type == "Playoff" {
                    EditPlayoffDialogView(tournament: tournament, match: target.match) { viewModel.save($0, for: target.match) }
                } else {
                    EditModalDialogView(tournament: tournament, target: target) { viewModel.save($0, for: target.match) }
                }
            }
    }
}
