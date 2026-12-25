//
//  RoundRobinViewModel.swift
//  tournaments
//
//  Created by Lukas Sarocky on 15.07.2024.
//

import SwiftUI
import RealmSwift

class TournamentGenerateModel: ObservableObject {
    @Published var tournament: Tournament
    @Published var table: [TournamentTable] = []
    @Published var matches: [TournamentMatch] = []
    @Published var selectedRound: Int = 1 {
        didSet {
            loadMatches()
            loadTable()
        }
    }
    
    @Published var selectedGroupIndex: Int = 0 {
        didSet {
            loadMatches()
            loadTable()
        }
    }
    private let realm: Realm
    
    init(tournament: Tournament) {
        self.tournament = tournament
        realm = RealmManager.shared.realm!
        
        loadMatches()
        loadTable()
    }
    
    var isGroupStageAndKO: Bool {
        tournament.type == "Group Stage and KO"
    }
    
    var rounds: [[TournamentMatch]] {
        var rounds: [[TournamentMatch]] = []
        for round in 1...max(1, numberOfRounds) {
            if isGroupStageAndKO {
                let matchesInRound = matches.filter { $0.fixturesRound == round &&
                    $0.groupIndex == (selectedGroupIndex + 1)
                }
                rounds.append(matchesInRound)
            }
            else {
                let matchesInRound = matches.filter { $0.fixturesRound == round}
                rounds.append(matchesInRound)
            }
        }
        print("GroupIndex: \(selectedGroupIndex + 1)")
        return rounds
    }
    
    
    var matchesForSelectedRound: [TournamentMatch] {
        rounds[safe: selectedRound - 1] ?? []
    }
    
    var numberOfRounds: Int {
        return matches.map { $0.fixturesRound }.max() ?? 0
    }
    
    func loadMatches() {
        let matches = realm.objects(TournamentMatch.self).filter("tournament == %@", tournament)
        self.matches = Array(matches)
        objectWillChange.send()
    }
    
    func loadTable() {
        let table = realm.objects(TournamentTable.self).filter("tournament == %@", tournament)
        self.table = Array(table)
        objectWillChange.send()
    }
    
    /// Saves a result and everything that follows from it: the table, or who plays in the next rounds.
    func save(_ result: MatchResult, for match: TournamentMatch) {
        RealmManager.safeWrite(realm, operation: "saveResult") {
            match.apply(result, isSeries: tournament.type == "Playoff")
            if !tournament.isKnockout(match) {
                tournament.recalculateTable()
            } else if tournament.type == "Loser Bracket" {
                updateLoserBracket()
            } else {
                updateBracket()
            }
        }
        loadMatches()
        loadTable()
    }

    /// Changes the points for a match and applies them to all results already entered.
    func savePoints(win: Int, draw: Int, loss: Int) {
        guard let settings = tournament.settings.first else { return }
        RealmManager.safeWrite(realm, operation: "savePoints") {
            settings.winPoints = win
            settings.drawPoints = draw
            settings.losePoints = loss
            tournament.recalculateTable()
        }
        loadTable()
    }

    /// Puts the winners of each round into the next one. A match keeps its result while its players stay the same.
    /// matchIndex runs from 1 through the whole bracket, round after round.
    private func updateBracket() {
        let firstRoundCount = tournament.matches.filter { $0.groupIndex == 0 && $0.fixturesRound == 1 }.count
        for round in 1..<max(1, tournament.finalRound) {
            let games = Array(tournament.matches).filter { $0.groupIndex == 0 && $0.fixturesRound == round }
            for (nextIndex, pair) in Dictionary(grouping: games, by: { ($0.matchIndex + 1) / 2 + firstRoundCount }) {
                let first = pair.first { !$0.matchIndex.isMultiple(of: 2) }.flatMap { tournament.winner(of: $0) }
                let second = pair.first { $0.matchIndex.isMultiple(of: 2) }.flatMap { tournament.winner(of: $0) }
                let existing = Array(tournament.matches).first {
                    $0.groupIndex == 0 && $0.fixturesRound == round + 1 && $0.matchIndex == nextIndex
                }
                if let existing {
                    existing.setPlayers(first, second)
                } else if first != nil || second != nil {
                    let next = TournamentMatch()
                    next.fixturesRound = round + 1
                    next.matchIndex = nextIndex
                    next.tournament = tournament
                    next.player1 = first
                    next.player2 = second
                    tournament.matches.append(next)
                }
            }
        }
    }

    private func updateLoserBracket() {
        let all = Array(tournament.matches)
        func find(_ bracket: Int, _ round: Int, _ slot: Int) -> TournamentMatch? {
            all.first { $0.groupIndex == bracket && $0.fixturesRound == round && $0.matchIndex == slot }
        }
        func winner(_ bracket: Int, _ round: Int, _ slot: Int) -> Player? {
            find(bracket, round, slot).flatMap { tournament.winner(of: $0) }
        }
        func loser(_ bracket: Int, _ round: Int, _ slot: Int) -> Player? {
            guard let game = find(bracket, round, slot), let winner = tournament.winner(of: game) else { return nil }
            return winner == game.player1 ? game.player2 : game.player1
        }

        let count = tournament.players.count
        let winnersRounds = Int(log2(Double(count)))
        guard winnersRounds > 1 else { return }
        for round in 2...winnersRounds {
            for slot in 0..<(count >> round) {
                find(0, round, slot)?.setPlayers(winner(0, round - 1, slot * 2), winner(0, round - 1, slot * 2 + 1))
            }
        }
        for round in 1...(2 * winnersRounds - 2) {
            for slot in 0..<(count >> ((round + 3) / 2)) {
                let game = find(-1, round, slot)
                if round == 1 {
                    game?.setPlayers(loser(0, 1, slot * 2), loser(0, 1, slot * 2 + 1))
                } else if round.isMultiple(of: 2) {
                    game?.setPlayers(winner(-1, round - 1, slot), loser(0, round / 2 + 1, slot))
                } else {
                    game?.setPlayers(winner(-1, round - 1, slot * 2), winner(-1, round - 1, slot * 2 + 1))
                }
            }
        }
        guard let final = find(-2, 1, 0) else { return }
        final.setPlayers(winner(0, winnersRounds, 0), winner(-1, 2 * winnersRounds - 2, 0))
        // The player from the losers bracket has to win twice.
        let needsReset = final.player2 != nil && tournament.winner(of: final) == final.player2
        find(-3, 1, 0)?.setPlayers(needsReset ? final.player1 : nil, needsReset ? final.player2 : nil)
    }
}

//Generovanie Round Robin
func generateRoundRobinMatches(players: [Player], tournament: Tournament, riposeMatches: Bool) -> [TournamentMatch] {
    var matches: [TournamentMatch] = []
    var players = players
    
    // Ak je nepárny počet hráčov, pridáme "BYE" hráča
    if players.count % 2 != 0 {
        players.append(Player(name: "BYE", team: ""))
    }
    
    for i in 1..<players.count {
        for j in 0..<players.count / 2 {
            let homeTeam = players[j]
            let awayTeam = players[players.count - 1 - j]
            
            // Preskočíme zápasy s "BYE" tímom
            if homeTeam.name == "BYE" || awayTeam.name == "BYE" {
                continue
            }
            
            let match = TournamentMatch()
            match.player1 = homeTeam
            match.player2 = awayTeam
            match.fixturesRound = i
            match.tournament = tournament
            matches.append(match)
            
            // Odveta (ak je povolená)
            if riposeMatches {
                let riposeMatch = TournamentMatch()
                riposeMatch.player1 = awayTeam
                riposeMatch.player2 = homeTeam
                riposeMatch.fixturesRound = players.count - 1 + i
                riposeMatch.tournament = tournament
                matches.append(riposeMatch)
            }
        }
        
        // Rotácia tímov pre ďalšie kolo
        let lastTeam = players.removeLast()
        players.insert(lastTeam, at: 1)
    }

    return matches
}



func generateElimination(players: [Player], tournament: Tournament) -> [TournamentMatch] {
    var matches: [TournamentMatch] = []
    let shuffledPlayers = players.shuffled()
    let numberOfMatches = shuffledPlayers.count / 2
    
    for i in 0..<numberOfMatches {
        let player1 = shuffledPlayers[i * 2]
        let player2 = shuffledPlayers[i * 2 + 1]
        
        // Vytvoření zápasu
        let match = TournamentMatch()
        match.player1 = player1
        match.player2 = player2
        match.fixturesRound = 1
        match.tournament = tournament
        match.matchIndex = i + 1
        
        switch tournament.type {
        case "Double Elimination":
            match.rematchFlag = 1
        default:
            break  // Žiadna špeciálna akcia pre iné typy turnajov
        }

        matches.append(match)
    }

    return matches
}

// groupIndex identifies the bracket: 0 winners, -1 losers, -2 grand final,
// -3 optional reset. matchIndex is the zero-based slot within a round.
func generateLoserBracket(players: [Player], tournament: Tournament) -> [TournamentMatch] {
    guard players.count >= 4, players.count.isMultiple(of: 2),
          players.count.nonzeroBitCount == 1 else { return [] }
    let rounds = Int(log2(Double(players.count)))
    let seeded = players.shuffled()
    var result: [TournamentMatch] = []

    for round in 1...rounds {
        for slot in 0..<(players.count >> round) {
            let match = TournamentMatch()
            match.tournament = tournament
            match.groupIndex = 0
            match.fixturesRound = round
            match.matchIndex = slot
            if round == 1 {
                match.player1 = seeded[slot * 2]
                match.player2 = seeded[slot * 2 + 1]
            }
            result.append(match)
        }
    }

    for round in 1...(2 * rounds - 2) {
        let slots = players.count >> ((round + 3) / 2)
        for slot in 0..<slots {
            let match = TournamentMatch()
            match.tournament = tournament
            match.groupIndex = -1
            match.fixturesRound = round
            match.matchIndex = slot
            result.append(match)
        }
    }

    for stage in [-2, -3] {
        let match = TournamentMatch()
        match.tournament = tournament
        match.groupIndex = stage
        match.fixturesRound = 1
        result.append(match)
    }
    return result
}

func generateGSKO(players: [Player], numberOfPlayersInGroup: Int, advancingPerGroup: Int, tournament: Tournament, riposeMatches: Bool) -> ([TournamentMatch], [TournamentTable]) {
    // Ak hráčov náhodne premiešame, každá skupina bude inak poskladaná
    let allPlayers = players.shuffled()
    let numberOfGroups = allPlayers.count / max(1, numberOfPlayersInGroup)
    guard numberOfGroups > 0 else { return ([], []) }
    
    // 1. Rozdelenie hráčov do skupín
    var groups: [[Player]] = Array(repeating: [], count: numberOfGroups)
    for (i, player) in allPlayers.enumerated() {
        groups[i % numberOfGroups].append(player)
    }
    
    // 2. Vygenerovanie Round Robin zápasov pre každú skupinu
    var groupMatches: [TournamentMatch] = []
    var groupTables: [TournamentTable] = [] // Tabuľky pre všetky skupiny
    
    for (groupIndex, originalGroupPlayers) in groups.enumerated() {
        // Skopírujeme hráčov danej skupiny, prípadne pridáme "BYE" pri nepárnom počte
        var groupPlayers = originalGroupPlayers
        if groupPlayers.count % 2 != 0 {
            groupPlayers.append(Player(name: "BYE", team: ""))
        }
        let groupCount = groupPlayers.count
        
        // Round Robin logika: i od 1 do groupCount-1
        for round in 1..<(groupCount) {
            for j in 0..<(groupCount / 2) {
                let homeIndex = j
                let awayIndex = groupCount - 1 - j
                let homeTeam = groupPlayers[homeIndex]
                let awayTeam = groupPlayers[awayIndex]
                
                if homeTeam.name == "BYE" || awayTeam.name == "BYE" { continue }
                let match = TournamentMatch()
                match.player1 = homeTeam
                match.player2 = awayTeam
                match.groupIndex = groupIndex + 1
                match.fixturesRound = round
                match.tournament = tournament

                groupMatches.append(match)

                // Odvety
                if riposeMatches {
                    let riposeMatch = TournamentMatch()
                    riposeMatch.player1 = awayTeam
                    riposeMatch.player2 = homeTeam
                    riposeMatch.fixturesRound = groupCount - 1 + round
                    riposeMatch.tournament = tournament
                    riposeMatch.groupIndex = groupIndex + 1

                    groupMatches.append(riposeMatch)
                }
            }
            
            // Implementujeme tzv. "circle shift" - posunieme posledného hráča dopredu
            let last = groupPlayers.removeLast()
            groupPlayers.insert(last, at: 1)
        }
        
        // 3. Vytvorenie tabuľky pre danú skupinu
        let tables = groupPlayers
            .filter { $0.name != "BYE" }
            .map { player in
                let table = TournamentTable(player: player, tournament: tournament)
                table.groupIndex = groupIndex + 1
                return table
            }
        
        groupTables.append(contentsOf: tables)
    }

    return (groupMatches, groupTables)
}



