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

    /// Winner of a knockout match, or nil while it is undecided.
    func winner(of match: TournamentMatch) -> Player? {
        var first = match.player1Score
        var second = match.player2Score
        guard match.isPlayed else { return nil }
        if hasTwoLegs(match) {
            guard match.isRematchPlayed else { return nil }
            first += match.player1ScoreRematch
            second += match.player2ScoreRematch
        } else if type == "Playoff" {
            guard max(first, second) >= (playOFFMatches ?? 0) / 2 + 1 else { return nil }
        }
        if first == second { return nil }
        return first > second ? match.player1 : match.player2
    }

    private func isDone(_ match: TournamentMatch) -> Bool {
        let isTableMatch = type == "Round Robin" || (type == "Group Stage and KO" && match.groupIndex > 0)
        return isTableMatch ? match.isPlayed : winner(of: match) != nil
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
}
