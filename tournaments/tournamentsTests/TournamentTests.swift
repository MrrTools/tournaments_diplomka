//
//  TournamentTests.swift
//  tournamentsTests
//
//  Plays tournaments through the view models, on an empty in-memory database.
//

import RealmSwift
import XCTest
@testable import Tournament_Management

final class TournamentTests: XCTestCase {
    private var realm: Realm!

    override func setUpWithError() throws {
        realm = try Realm(configuration: Realm.Configuration(inMemoryIdentifier: UUID().uuidString))
        RealmManager.shared.realm = realm
    }

    // MARK: - Helpers

    private func draft(_ type: String, players: Int, sport: String = "Football") -> NewTournamentViewModel {
        let draft = NewTournamentViewModel(onSave: {})
        draft.selectedSport = sport
        draft.selectedType = type
        draft.numberOfPlayers = Double(players)
        draft.players = (1...players).map { "Player \($0)" }
        draft.tournamentName = "Cup"
        draft.owner = "Owner"
        return draft
    }

    private func save(_ draft: NewTournamentViewModel) throws -> Tournament {
        draft.saveTournament()
        return try XCTUnwrap(realm.objects(Tournament.self).first)
    }

    private func bracketMatch(_ tournament: Tournament, _ index: Int) throws -> TournamentMatch {
        try XCTUnwrap(Array(tournament.matches).first { $0.groupIndex == 0 && $0.matchIndex == index })
    }

    private func points(_ tournament: Tournament, _ player: Player?) -> Int? {
        Array(tournament.table).first { $0.player == player }?.points
    }

    // MARK: - Creating

    func testGroupsMatchTheStoredNumberWhenNoSizeWasChosen() throws {
        for players in [4, 8, 16, 32, 64] {
            try realm.write { realm.deleteAll() }
            let tournament = try save(draft("Group Stage and KO", players: players))
            let groups = Set(Array(tournament.matches).map { $0.groupIndex })
            XCTAssertEqual(groups.count, tournament.numberOfGroups, "\(players) players")
        }
    }

    func testNotEveryoneAdvancesFromGroupsByDefault() throws {
        let tournament = try save(draft("Group Stage and KO", players: 4))
        XCTAssertEqual(tournament.numberOfAdvancePlayers, 1)
    }

    func testGroupSizeLeftFromMorePlayersIsCorrected() throws {
        let draft = draft("Group Stage and KO", players: 64)
        draft.numberOfGroupPlayers = 16
        draft.numberOfPlayers = 8
        let tournament = try save(draft)
        XCTAssertEqual(tournament.table.count, 8)
        XCTAssertGreaterThan(try XCTUnwrap(tournament.numberOfGroups), 0)
    }

    func testBracketIsNotSavedWithPlayerCountItCannotUse() {
        draft("Loser Bracket", players: 2, sport: "Hockey").saveTournament()
        draft("Single Elimination", players: 5).saveTournament()
        XCTAssertEqual(realm.objects(Tournament.self).count, 0)
    }

    // MARK: - Draws

    func testChosenPlayerAdvancesAfterDraw() throws {
        let tournament = try save(draft("Single Elimination", players: 4))
        let model = TournamentGenerateModel(tournament: tournament)
        let match = try bracketMatch(tournament, 1)
        model.save(MatchResult(score1: 1, score2: 1, tiebreakWinner: 2), for: match)
        XCTAssertEqual(try bracketMatch(tournament, 3).player1, match.player2)
    }

    func testChosenPlayerAdvancesWhenTwoLegsEndLevel() throws {
        let tournament = try save(draft("Double Elimination", players: 4))
        let model = TournamentGenerateModel(tournament: tournament)
        let match = try bracketMatch(tournament, 1)
        let secondLeg = MatchResult(score1: 0, score2: 1, leg: 1)
        XCTAssertFalse(tournament.needsTiebreak(match, after: secondLeg))

        model.save(MatchResult(score1: 1, score2: 0), for: match)
        XCTAssertTrue(tournament.needsTiebreak(match, after: secondLeg))
        XCTAssertNil(tournament.winner(of: match))

        model.save(MatchResult(score1: 0, score2: 1, leg: 1, tiebreakWinner: 1), for: match)
        XCTAssertEqual(try bracketMatch(tournament, 3).player1, match.player1)
    }

    func testDrawInLeagueNeedsNoTiebreak() throws {
        let tournament = try save(draft("Round Robin", players: 4))
        XCTAssertFalse(tournament.needsTiebreak(tournament.matches[0], after: MatchResult(score1: 1, score2: 1)))
    }

    func testChosenPlayerAdvancesAfterDrawInLoserBracket() throws {
        let tournament = try save(draft("Loser Bracket", players: 4))
        let model = TournamentGenerateModel(tournament: tournament)
        let match = try bracketMatch(tournament, 0)
        model.save(MatchResult(score1: 2, score2: 2, tiebreakWinner: 2), for: match)
        let next = try XCTUnwrap(Array(tournament.matches).first { $0.groupIndex == 0 && $0.fixturesRound == 2 })
        let loserMatch = try XCTUnwrap(Array(tournament.matches).first { $0.groupIndex == -1 && $0.fixturesRound == 1 })
        XCTAssertEqual(next.player1, match.player2)
        XCTAssertEqual(loserMatch.player1, match.player1)
    }

    // MARK: - Corrections

    func testChangedWinnerClearsLaterRounds() throws {
        let tournament = try save(draft("Single Elimination", players: 8))
        let model = TournamentGenerateModel(tournament: tournament)
        for index in 1...7 {
            model.save(MatchResult(score1: 2, score2: 0), for: try bracketMatch(tournament, index))
        }
        let first = try bracketMatch(tournament, 1)
        let semifinal = try bracketMatch(tournament, 5)
        let otherSemifinal = try bracketMatch(tournament, 6)
        let final = try bracketMatch(tournament, 7)
        let correction = MatchResult(score1: 0, score2: 1)
        XCTAssertTrue(tournament.clearsLaterResults(first, saving: correction))

        model.save(correction, for: first)

        XCTAssertEqual(semifinal.player1, first.player2)
        XCTAssertFalse(semifinal.isPlayed)
        XCTAssertEqual(semifinal.player1Score, 0)
        XCTAssertTrue(otherSemifinal.isPlayed)
        XCTAssertNil(final.player1)
        XCTAssertEqual(final.player2, otherSemifinal.player1)
        XCTAssertFalse(final.isPlayed)
    }

    func testCorrectedScoreWithSameWinnerKeepsLaterRounds() throws {
        let tournament = try save(draft("Single Elimination", players: 4))
        let model = TournamentGenerateModel(tournament: tournament)
        for index in 1...3 {
            model.save(MatchResult(score1: 2, score2: 0), for: try bracketMatch(tournament, index))
        }
        let first = try bracketMatch(tournament, 1)
        let correction = MatchResult(score1: 5, score2: 0)
        XCTAssertFalse(tournament.clearsLaterResults(first, saving: correction))
        model.save(correction, for: first)
        XCTAssertTrue(try bracketMatch(tournament, 3).isPlayed)
    }

    func testFinalDoesNotCreateAnotherMatch() throws {
        let tournament = try save(draft("Single Elimination", players: 4))
        let model = TournamentGenerateModel(tournament: tournament)
        for index in 1...3 {
            model.save(MatchResult(score1: 2, score2: 0), for: try bracketMatch(tournament, index))
        }
        XCTAssertEqual(tournament.matches.count, 3)
    }

    func testGroupMatchesDoNotFillTheKnockoutStage() throws {
        let tournament = try save(draft("Group Stage and KO", players: 8))
        let model = TournamentGenerateModel(tournament: tournament)
        for match in Array(tournament.matches) { model.save(MatchResult(score1: 1, score2: 0), for: match) }
        XCTAssertFalse(Array(tournament.matches).contains { $0.groupIndex == 0 })

        GSKOViewModel(viewModel: model).proceedAfterAllResults()
        for index in 1...3 {
            model.save(MatchResult(score1: 3, score2: 1), for: try bracketMatch(tournament, index))
        }
        let final = try bracketMatch(tournament, 3)
        XCTAssertEqual(tournament.winner(of: final), final.player1)
    }

    func testPlayoffMatchCanBeTakenBack() throws {
        let draft = draft("Playoff", players: 4, sport: "Hockey")
        draft.playOFFMatches = 3
        let tournament = try save(draft)
        let model = TournamentGenerateModel(tournament: tournament)
        let series = try bracketMatch(tournament, 1)
        model.save(MatchResult(score1: 1, score2: 0, sets: "3:1;"), for: series)
        model.save(MatchResult(score1: 2, score2: 0, sets: "3:1;4:2;"), for: series)
        XCTAssertEqual(try bracketMatch(tournament, 3).player1, series.player1)

        let shorter = try XCTUnwrap(MatchResult.removingLastMatch(from: series))
        XCTAssertEqual([shorter.score1, shorter.score2], [1, 0])
        XCTAssertEqual(shorter.sets, "3:1;")
        model.save(shorter, for: series)
        XCTAssertNil(try bracketMatch(tournament, 3).player1)

        model.save(try XCTUnwrap(MatchResult.removingLastMatch(from: series)), for: series)
        XCTAssertFalse(series.isPlayed)
        XCTAssertNil(MatchResult.removingLastMatch(from: series))
    }

    // MARK: - Table

    func testChangedPointsApplyToResultsAlreadyEntered() throws {
        let tournament = try save(draft("Round Robin", players: 4))
        let model = TournamentGenerateModel(tournament: tournament)
        let match = tournament.matches[0]
        model.save(MatchResult(score1: 2, score2: 1), for: match)
        XCTAssertEqual(points(tournament, match.player1), 3)

        model.savePoints(win: 2, draw: 1, loss: 0)
        XCTAssertEqual(points(tournament, match.player1), 2)

        model.save(MatchResult(score1: 0, score2: 1), for: match)
        XCTAssertEqual(points(tournament, match.player1), 0)
        XCTAssertEqual(points(tournament, match.player2), 2)
        let row = try XCTUnwrap(Array(tournament.table).first { $0.player == match.player2 })
        XCTAssertEqual([row.wins, row.draws, row.losses, row.goalsScored, row.goalsConceded], [1, 0, 0, 1, 0])
    }

    // MARK: - Racing

    func testRacingIsOfferedWithoutTheTrademark() {
        let draft = NewTournamentViewModel(onSave: {})
        XCTAssertNil(draft.sportTypes["F1"])
        XCTAssertEqual(draft.sportTypes["Racing"], ["Championship"])
    }

    func testDriverWithoutTeamGetsPoints() throws {
        let draft = draft("Championship", players: 2, sport: "Racing")
        draft.f1Teams = ["", "Red"]
        let tournament = try save(draft)
        XCTAssertEqual(Array(tournament.f1TeamTable).map { $0.teamName }, ["Red"])
        let model = F1ViewModel(tournament: tournament)
        model.addRace(name: "Spa", country: "Belgium", laps: 44, date: Date(), raceNumber: 1)
        let noTeam = try XCTUnwrap(model.races.first { $0.player?.team == "" })
        let other = try XCTUnwrap(model.races.first { $0.player?.team == "Red" })
        model.saveRaceOrder(finishers: [noTeam, other], retired: [])
        XCTAssertEqual(model.playerStandings.map { $0.totalPoints }, [25, 18])
        XCTAssertEqual(model.playerStandings.first?.player, noTeam.player)
        XCTAssertEqual(model.teamStandings.map { $0.totalPoints }, [18])
    }

    // MARK: - Date

    func testDateOfEachLegIsSaved() throws {
        let tournament = try save(draft("Double Elimination", players: 4))
        let model = TournamentGenerateModel(tournament: tournament)
        let match = try bracketMatch(tournament, 1)
        let first = Date(timeIntervalSince1970: 1_000_000)
        let second = Date(timeIntervalSince1970: 2_000_000)
        model.save(MatchResult(score1: 1, score2: 0, date: first), for: match)
        model.save(MatchResult(score1: 1, score2: 0, leg: 1, date: second), for: match)
        XCTAssertEqual(match.matchDate, first)
        XCTAssertEqual(match.rematchDate, second)
    }
}
