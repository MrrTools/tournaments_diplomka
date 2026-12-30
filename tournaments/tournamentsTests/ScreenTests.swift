//
//  ScreenTests.swift
//  tournamentsTests
//
//  Opens every screen in the window sizes an iPad can give the app.
//  Set SCREENSHOT_DIR to keep the pictures.
//

import RealmSwift
import SwiftUI
import XCTest
@testable import Tournament_Management

@MainActor
final class ScreenTests: XCTestCase {
    private struct Size {
        let name: String
        let size: CGSize
        var compact = false
    }

    private let sizes = [
        Size(name: "landscape", size: CGSize(width: 1376, height: 1032)),
        Size(name: "portrait", size: CGSize(width: 1032, height: 1376)),
        Size(name: "mini", size: CGSize(width: 744, height: 1133)),
        Size(name: "narrow", size: CGSize(width: 375, height: 1032), compact: true)
    ]
    private let names = ["Adam Novák", "Barbora Kováčová", "Cyril Horváth", "Dana Balážová",
                         "Emil Varga", "Filip Tóth", "Gabriela Nagyová", "Hugo Molnár"]

    override func setUp() async throws {
        RealmManager.shared.realm = try await Realm(configuration: Realm.Configuration(inMemoryIdentifier: UUID().uuidString))
    }

    func testHome() async throws {
        try await check("home-empty") { MainPageView() }
        try create("Group Stage and KO")
        try create("Championship", sport: "Racing")
        try create("Single Elimination", sport: "Tennis")
        try await check("home") { MainPageView() }
    }

    func testNewTournament() async throws {
        for (step, name) in [(NewTournamentView.Step.format, "format"), (.players, "players"), (.details, "details")] {
            try await check("new-\(name)") {
                NavigationStack { NewTournamentView(viewModel: self.draft("Group Stage and KO"), step: step) }
            }
        }
        try await check("new-racing-players") {
            NavigationStack { NewTournamentView(viewModel: self.draft("Championship", sport: "Racing"), step: .players) }
        }
    }

    func testLeague() async throws {
        let model = TournamentGenerateModel(tournament: try create("Round Robin"))
        play(model, rounds: 1...3)
        try await check("league") { NavigationStack { RoundRobinView(viewModel: model) } }
    }

    func testGroupsAndKnockout() async throws {
        let model = TournamentGenerateModel(tournament: try create("Group Stage and KO"))
        play(model, rounds: 1...2)
        try await check("groups") { NavigationStack { GSKOView(gskoVM: GSKOViewModel(viewModel: model)) } }
        play(model, rounds: 3...3)
        GSKOViewModel(viewModel: model).proceedAfterAllResults()
        try await check("groups-knockout") { NavigationStack { GSKOView(gskoVM: GSKOViewModel(viewModel: model)) } }
    }

    func testBrackets() async throws {
        for type in ["Single Elimination", "Double Elimination", "Loser Bracket"] {
            let model = TournamentGenerateModel(tournament: try create(type))
            try await check("bracket-\(type)") { NavigationStack { KnockoutView(viewModel: model) } }
        }
    }

    func testScoreSheets() async throws {
        let match = try create("Single Elimination")
        try await check("score") {
            EditModalDialogView(tournament: match, target: ScoreTarget(match: match.matches[0])) { _ in }
        }
        let tennis = try create("Single Elimination", sport: "Tennis")
        try await check("score-tennis") {
            EditModalDialogView(tournament: tennis, target: ScoreTarget(match: tennis.matches[0])) { _ in }
        }
        let playoff = try create("Playoff", sport: "Hockey")
        try await check("score-playoff") {
            EditPlayoffDialogView(tournament: playoff, match: playoff.matches[0]) { _ in }
        }
    }

    func testRacing() async throws {
        let model = F1ViewModel(tournament: try create("Championship", sport: "Racing"))
        try await check("racing-new") { NavigationStack { F1View(viewModel: model) } }
        model.addRace(name: "City circuit", country: "Slovakia", laps: 44, date: Date(), raceNumber: 1)
        model.saveRaceOrder(finishers: model.races, retired: [])
        model.addRace(name: "Mountain circuit", country: "Austria", laps: 50, date: Date(), raceNumber: 2)
        try await check("racing") { NavigationStack { F1View(viewModel: model) } }
        try await check("race-details") { RaceEntryDetailsView(entry: model.races[0], viewModel: model) }
    }

    func testAbout() async throws {
        try await check("about") { AboutView() }
    }

    // MARK: - Helpers

    private func draft(_ type: String, sport: String = "Football") -> NewTournamentViewModel {
        let draft = NewTournamentViewModel(onSave: {})
        draft.select(sport: sport)
        draft.select(type: type)
        draft.setPlayerCount(names.count)
        draft.players = names
        if sport == "Racing" { draft.f1Teams = names.indices.map { "Team \($0 / 2 + 1)" } }
        draft.tournamentName = "Winter cup"
        draft.owner = "Sports club"
        return draft
    }

    @discardableResult
    private func create(_ type: String, sport: String = "Football") throws -> Tournament {
        let draft = draft(type, sport: sport)
        XCTAssertTrue(draft.saveTournament())
        let realm = try XCTUnwrap(RealmManager.shared.realm)
        return try XCTUnwrap(realm.objects(Tournament.self).first { $0.type == type && $0.sport == sport })
    }

    private func play(_ model: TournamentGenerateModel, rounds: ClosedRange<Int>) {
        for (index, match) in Array(model.tournament.matches).enumerated()
        where rounds.contains(match.fixturesRound) && !match.isPlayed {
            model.save(MatchResult(score1: index % 4, score2: (index + 2) % 3), for: match)
        }
    }

    private func check<Content: View>(_ name: String, @ViewBuilder content: () -> Content) async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        for size in sizes {
            let window = UIWindow(windowScene: scene)
            window.frame = CGRect(origin: .zero, size: size.size)
            window.traitOverrides.horizontalSizeClass = size.compact ? .compact : .regular
            window.overrideUserInterfaceStyle = .dark
            window.rootViewController = UIHostingController(rootView: content().tint(Theme.accent))
            window.isHidden = false
            window.layoutIfNeeded()
            try await Task.sleep(for: .milliseconds(700))

            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let image = UIGraphicsImageRenderer(size: size.size, format: format).image { _ in
                XCTAssertTrue(window.drawHierarchy(in: window.bounds, afterScreenUpdates: true), "\(name) \(size.name)")
            }
            if let directory = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"] {
                try image.pngData()?.write(to: URL(fileURLWithPath: directory).appendingPathComponent("\(name)-\(size.name).png"))
            }
            window.isHidden = true
        }
    }
}
