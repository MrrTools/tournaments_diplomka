//
//  TournamentProgress.swift
//  tournaments
//
//  Read-only facts about a tournament that the screens show.
//

import Foundation
import RealmSwift

extension Tournament {
    /// Number of the round in which the bracket ends.
    var finalRound: Int {
        let size = type == "Group Stage and KO"
            ? (numberOfGroups ?? 4) * (numberOfAdvancePlayers ?? 2)
            : players.count
        return size > 1 ? Int(log2(Double(size))) : 0
    }

    func hasTwoLegs(_ match: TournamentMatch) -> Bool {
        switch type {
        case "Double Elimination":
            return true
        case "Group Stage and KO":
            guard match.groupIndex == 0 else { return false }
            return riposeKnockOut == true || (riposeFinal == true && match.fixturesRound == finalRound)
        default:
            return false
        }
    }

    /// Matches that decide who advances, as opposed to matches counted in a table.
    func isKnockout(_ match: TournamentMatch) -> Bool {
        type != "Round Robin" && !(type == "Group Stage and KO" && match.groupIndex > 0)
    }

    /// Winner of a knockout match, or nil while it is undecided.
    func winner(of match: TournamentMatch) -> Player? {
        guard let score = totalScore(of: match) else { return nil }
        return player(leading: score, tiebreakWinner: match.tiebreakWinner, in: match)
    }

    /// True when the result would leave a knockout match level, so that someone has to be chosen to advance.
    func needsTiebreak(_ match: TournamentMatch, after result: MatchResult) -> Bool {
        guard isKnockout(match), let score = totalScore(of: match, after: result) else { return false }
        return score.first == score.second
    }

    /// True when saving the result changes who advances and results of later matches would be lost.
    func clearsLaterResults(_ match: TournamentMatch, saving result: MatchResult) -> Bool {
        guard isKnockout(match), let old = winner(of: match) else { return false }
        let new = totalScore(of: match, after: result)
            .flatMap { player(leading: $0, tiebreakWinner: result.tiebreakWinner, in: match) }
        guard old != new else { return false }
        let moved = [match.player1, match.player2].compactMap { $0 }
        // In a loser bracket the later stages have lower group indexes.
        return Array(matches).contains { later in
            guard later.isPlayed || later.isRematchPlayed, isKnockout(later) else { return false }
            guard later.groupIndex < match.groupIndex
                    || (later.groupIndex == match.groupIndex && later.fixturesRound > match.fixturesRound) else { return false }
            return moved.contains { $0 == later.player1 || $0 == later.player2 }
        }
    }

    /// Final score over all legs, or nil while a leg or a part of the series is missing.
    private func totalScore(of match: TournamentMatch, after result: MatchResult? = nil) -> (first: Int, second: Int)? {
        var legs: [(Int, Int)?] = [
            match.isPlayed ? (match.player1Score, match.player2Score) : nil,
            match.isRematchPlayed ? (match.player1ScoreRematch, match.player2ScoreRematch) : nil
        ]
        if let result { legs[result.leg] = (result.score1, result.score2) }
        guard let first = legs[0] else { return nil }
        if hasTwoLegs(match) {
            guard let second = legs[1] else { return nil }
            return (first.0 + second.0, first.1 + second.1)
        }
        if type == "Playoff" {
            guard max(first.0, first.1) >= (playOFFMatches ?? 0) / 2 + 1 else { return nil }
        }
        return first
    }

    private func player(leading score: (first: Int, second: Int), tiebreakWinner: Int, in match: TournamentMatch) -> Player? {
        if score.first != score.second { return score.first > score.second ? match.player1 : match.player2 }
        switch tiebreakWinner {
        case 1: return match.player1
        case 2: return match.player2
        default: return nil
        }
    }

    private func isDone(_ match: TournamentMatch) -> Bool {
        isKnockout(match) ? winner(of: match) != nil : match.isPlayed
    }

    var progress: (played: Int, total: Int) {
        if type == "Championship" {
            let finished = Array(f1Race).filter { Int($0.finished) != nil || $0.position != nil }
            return (Set(finished.map { $0.raceNumber }).count, numberOfRaces ?? 0)
        }
        // The optional reset of the grand final (-3) is not counted.
        let all = Array(matches).filter { $0.groupIndex != -3 }
        let played = all.filter { isDone($0) }.count
        switch type {
        case "Round Robin", "Loser Bracket":
            return (played, all.count)
        case "Group Stage and KO":
            let groupMatches = all.filter { $0.groupIndex > 0 }.count
            let bracket = max(0, (numberOfGroups ?? 4) * (numberOfAdvancePlayers ?? 2) - 1)
            return (played, groupMatches + bracket)
        default:
            return (played, max(0, players.count - 1))
        }
    }

    var nextMatch: TournamentMatch? {
        Array(matches)
            .filter { $0.player1 != nil && $0.player2 != nil && !isDone($0) }
            .min { $0.fixturesRound < $1.fixturesRound }
    }

    /// Counts the table again from all entered results. Call inside a write transaction.
    func recalculateTable() {
        guard let points = settings.first else { return }
        let rows = Array(table)
        for row in rows {
            row.points = 0
            row.wins = 0
            row.draws = 0
            row.losses = 0
            row.goalsScored = 0
            row.goalsConceded = 0
        }
        func add(_ player: Player?, scored: Int, conceded: Int) {
            guard let player, let row = rows.first(where: { $0.player == player }) else { return }
            row.goalsScored += scored
            row.goalsConceded += conceded
            if scored > conceded {
                row.wins += 1
                row.points += points.winPoints
            } else if scored < conceded {
                row.losses += 1
                row.points += points.losePoints
            } else {
                row.draws += 1
                row.points += points.drawPoints
            }
        }
        for match in Array(matches) where match.isPlayed && !isKnockout(match) {
            add(match.player1, scored: match.player1Score, conceded: match.player2Score)
            add(match.player2, scored: match.player2Score, conceded: match.player1Score)
        }
    }
}

extension TournamentMatch {
    func apply(_ result: MatchResult, isSeries: Bool) {
        if result.leg == 1 {
            player1ScoreRematch = result.score1
            player2ScoreRematch = result.score2
            isRematchPlayed = true
            rematchDate = result.date
        } else {
            player1Score = result.score1
            player2Score = result.score2
            // A series is empty again when its last match was taken back.
            isPlayed = !isSeries || result.score1 + result.score2 > 0
            matchDate = result.date
        }
        setsString = result.sets
        tiebreakWinner = result.tiebreakWinner
    }

    /// Seats the players. The result is erased only when they are different from the current ones.
    func setPlayers(_ first: Player?, _ second: Player?) {
        let isSame = (player1 == first && player2 == second) || (player1 == second && player2 == first)
        if isSame { return }
        player1 = first
        player2 = second
        player1Score = 0
        player2Score = 0
        player1ScoreRematch = 0
        player2ScoreRematch = 0
        isPlayed = false
        isRematchPlayed = false
        setsString = nil
        tiebreakWinner = 0
    }
}
