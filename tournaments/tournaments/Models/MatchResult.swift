//
//  MatchResult.swift
//  tournaments
//

import Foundation

/// Result entered for one match, for one leg of it, or for a playoff series.
struct MatchResult {
    var score1: Int
    var score2: Int
    /// Sets in tennis or matches of a playoff series, for example "6:4;6:3".
    var sets = ""
    /// 0 is the first leg, 1 the second.
    var leg = 0
    var date = Date()
    /// Player (1 or 2) who advances from a level knockout match, 0 when there is none.
    var tiebreakWinner = 0

    /// State of a playoff series without its last match, or nil when nothing was played.
    static func removingLastMatch(from series: TournamentMatch) -> MatchResult? {
        var results = (series.setsString ?? "").split(separator: ";").map(String.init)
        guard results.popLast() != nil else { return nil }
        let scores = results.map { $0.split(separator: ":").compactMap { Int($0) } }.filter { $0.count == 2 }
        return MatchResult(
            score1: scores.filter { $0[0] > $0[1] }.count,
            score2: scores.filter { $0[1] > $0[0] }.count,
            sets: results.map { $0 + ";" }.joined(),
            date: series.matchDate
        )
    }
}
