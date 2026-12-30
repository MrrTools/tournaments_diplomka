//  MainPageView.swift
//  tournaments
//
//  Created by Lukas Sarocky on 07.07.2024.

import SwiftUI
import RealmSwift

struct MainPageView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @StateObject private var viewModel = MainPageViewModel()
    @State private var tournamentToDelete: Tournament?
    @State private var showAbout = false

    private var isCompact: Bool { horizontalSizeClass == .compact }

    private var tournaments: [Tournament] {
        viewModel.tournaments.sorted { $0.createdDate > $1.createdDate }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    header

                    if tournaments.isEmpty {
                        emptyState
                    } else {
                        if let current = tournaments.first(where: { $0.nextMatch != nil }) {
                            NavigationLink { viewModel.destinationView(for: current) } label: {
                                NextMatchBanner(tournament: current)
                            }
                            .buttonStyle(.plain)
                        }
                        Text("All tournaments").font(.title2.bold())
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 18)], spacing: 18) {
                            ForEach(tournaments, id: \._id) { tournament in
                                NavigationLink { viewModel.destinationView(for: tournament) } label: {
                                    TournamentCard(tournament: tournament)
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button("Delete tournament", systemImage: "trash", role: .destructive) {
                                        tournamentToDelete = tournament
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(28)
            }
            .background(Theme.background)
            .foregroundStyle(.white)
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { viewModel.loadTournaments() }
            .sheet(isPresented: $showAbout) { AboutView() }
            .alert("Delete this tournament?", isPresented: Binding(
                get: { tournamentToDelete != nil },
                set: { if !$0 { tournamentToDelete = nil } }
            ), presenting: tournamentToDelete) { tournament in
                Button("Delete", role: .destructive) { viewModel.deleteTournament(tournament: tournament) }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("All its matches and results will be deleted.")
            }
        }
    }

    private func newTournamentLink(_ title: String = "New tournament") -> some View {
        NavigationLink {
            NewTournamentView(viewModel: NewTournamentViewModel(onSave: { viewModel.loadTournaments() }))
        } label: {
            Label(title, systemImage: "plus").fixedSize()
        }
        .accessibilityLabel("New tournament")
        .buttonStyle(PrimaryButtonStyle())
    }

    private var header: some View {
        HStack(spacing: 14) {
            Text("Tournaments")
                .font(.display(isCompact ? 34 : 46))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            newTournamentLink(isCompact ? "New" : "New tournament")
            Button { showAbout = true } label: {
                Image(systemName: "info")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(Theme.raised, in: RoundedRectangle(cornerRadius: 12))
            }
            .accessibilityLabel("About the app")
        }
    }

    private var emptyState: some View {
        VStack(spacing: 18) {
            Image(systemName: "trophy.fill")
                .font(.system(size: 72))
                .foregroundStyle(Theme.accent)
            Text("No tournaments yet").font(.title.bold())
            Text("Pick a sport and a format, add players and start playing.")
                .foregroundStyle(Theme.muted)
            newTournamentLink()
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 90)
    }
}

private struct NextMatchBanner: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    let tournament: Tournament
    @State private var width: CGFloat = 0

    var body: some View {
        let layout = horizontalSizeClass == .regular
            ? AnyLayout(HStackLayout(spacing: 32))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: 20))
        layout {
            VStack(alignment: .leading, spacing: 8) {
                Text("Next match").font(.headline)
                Text(tournament.name)
                    .font(.display(40))
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                Text(tournament.sport + ", " + Labels.formatName(tournament.type))
                Text("Continue")
                    .font(.headline)
                    .foregroundStyle(.black)
                    .padding(.horizontal, 26)
                    .frame(minHeight: 48)
                    .background(.white, in: RoundedRectangle(cornerRadius: 12))
                    .padding(.top, 10)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let match = tournament.nextMatch {
                HStack(spacing: 0) {
                    VStack(spacing: 12) {
                        player(match.player1)
                        player(match.player2)
                    }
                    .frame(maxWidth: 280)
                    // Without the picture the names fit in a narrow window.
                    if width >= 800 {
                        PairConnector()
                            .stroke(.white, lineWidth: 4)
                            .frame(width: 40, height: 72)
                        Image(systemName: "trophy.fill")
                            .font(.system(size: 60))
                            .padding(.leading, 16)
                    }
                }
            }
        }
        .foregroundStyle(.white)
        .padding(26)
        .background(Color(red: 0.42, green: 0.16, blue: 0.62), in: RoundedRectangle(cornerRadius: 22))
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .accessibilityElement(children: .combine)
    }

    private func player(_ player: Player?) -> some View {
        HStack(spacing: 12) {
            PlayerAvatar(name: player?.name ?? "", photoData: player?.photoData)
            Text(player?.name ?? "TBD")
                .font(.display(26))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .frame(height: 60)
        .background(.black, in: RoundedRectangle(cornerRadius: 10))
    }
}

private struct TournamentCard: View {
    let tournament: Tournament

    var body: some View {
        let progress = tournament.progress
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Image(systemName: Labels.sportIcon(tournament.sport))
                    .font(.title2)
                    .frame(width: 52, height: 52)
                    .background(Theme.accent.opacity(0.35), in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 2) {
                    Text(tournament.name).font(.title3.bold()).lineLimit(1)
                    Text(Labels.formatName(tournament.type))
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(Theme.muted)
            }
            SegmentedProgress(played: progress.played, total: progress.total)
            HStack {
                Text(tournament.type == "Championship"
                     ? "\(progress.played) of \(progress.total) races"
                     : "\(progress.played) of \(progress.total) matches")
                Spacer()
                Text(tournament.owner).lineLimit(1)
                Text(tournament.createdDate.formatted(date: .abbreviated, time: .omitted))
            }
            .font(.footnote)
            .foregroundStyle(Theme.muted)
        }
        .card()
        .contentShape(RoundedRectangle(cornerRadius: 18))
        .accessibilityElement(children: .combine)
    }
}
