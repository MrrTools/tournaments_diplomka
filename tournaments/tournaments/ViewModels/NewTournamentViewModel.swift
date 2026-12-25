//
//  NewTournamentViewModel.swift
//  tournaments
//
//  Created by Lukas Sarocky on 07.07.2024.
//

//definition
//@Published checking swiftUI changes and refresh the view

import RealmSwift
import SwiftUI

class NewTournamentViewModel: ObservableObject {
    @Published var tournamentName: String = ""
    @Published var owner: String = ""
    @Published var selectedSport: String? = nil
    @Published var selectedType: String? = nil
    @Published var groupNumber: Int? = nil
    @Published var numberOfPlayers: Double = 2 {
        didSet {
            updatePlayersArray()
        }
    }
    @Published var riposeMateches: Bool = false
    @Published var riposeFinal: Bool = false
    @Published var riposeKnockOut: Bool = false
    @Published var numberOfRaces: Double = 3
    @Published var players: [String] = Array(repeating: "", count: 2)
    @Published var isEditing: Bool = false
    @Published var playerPhotos: [Int: UIImage] = [:]
    @Published var f1Teams: [String] = Array(repeating: "", count: 2)
    @Published var playOFFMatches: Int? = nil
    @Published var numberOfGroupPlayers: Int? = nil
    @Published var numberOfAdvancePlayers: Int? = nil
    @Published var createdDate: Date = Date()
    @Published var backgroundImage: UIImage? = nil
    
    let sportTypes: [String: [String]] = [
        "Football": ["Single Elimination", "Double Elimination", "Loser Bracket", "Round Robin", "Group Stage and KO"],
        "Hockey": ["Single Elimination", "Loser Bracket", "Round Robin", "Playoff", "Group Stage and KO"],
        "Tennis": ["Single Elimination", "Loser Bracket"],
        "F1": ["Championship"]
    ]
    
    let advanceTeams: [Int: [Int]] = [
        2: [1],
        4: [1,2],
        8: [1,2,4],
        16: [1,2,4]
    ]
    
    let onSave: () -> Void
    
    init(onSave: @escaping () -> Void) {
        self.onSave = onSave
    }

    /// Player counts the selected format can be played with.
    var availableCounts: [Int] {
        switch selectedType {
        case "Group Stage and KO", "Loser Bracket":
            return [4, 8, 16, 32, 64]
        case "Playoff":
            return [2, 4, 8, 16]
        case "Single Elimination", "Double Elimination":
            return [2, 4, 8, 16, 32, 64]
        default:
            return Array(2...64)
        }
    }

    func select(sport: String) {
        selectedSport = sport
        if let type = selectedType, sportTypes[sport]?.contains(type) == true { return }
        select(type: sportTypes[sport]?.first)
    }

    func select(type: String?) {
        selectedType = type
        if type == "Playoff" && playOFFMatches == nil { playOFFMatches = 3 }
        let current = Int(numberOfPlayers)
        let closest = availableCounts.min { abs($0 - current) < abs($1 - current) }
        setPlayerCount(closest ?? current)
    }

    func setPlayerCount(_ count: Int) {
        numberOfPlayers = Double(count)
        guard selectedType == "Group Stage and KO" else { return }
        setGroupSize(teamsPerGroupOptions.contains(4) ? 4 : teamsPerGroupOptions.first ?? 2)
    }

    func setGroupSize(_ size: Int) {
        numberOfGroupPlayers = size
        numberOfAdvancePlayers = advancingOptions.contains(2) ? 2 : advancingOptions.first
    }

    private func updatePlayersArray() {
        let count = Int(numberOfPlayers)
        if players.count < count {
            players.append(contentsOf: Array(repeating: "", count: count - players.count))
            f1Teams.append(contentsOf: Array(repeating: "", count: count - f1Teams.count))
        } else if players.count > count {
            players.removeLast(players.count - count)
            f1Teams.removeLast(f1Teams.count - count)
        }
    }
    
    private func calculateNumberOfGroups(for players: [Player]) -> Int {
        let groupSize = numberOfGroupPlayers ?? teamsPerGroupOptions.first ?? 2
        return players.count / groupSize
    }
    
    /// Returns false when the tournament could not be created.
    @discardableResult
    func saveTournament() -> Bool {
        guard availableCounts.contains(players.count) else { return false }
        if selectedType == "Group Stage and KO" {
            if !teamsPerGroupOptions.contains(numberOfGroupPlayers ?? 0) {
                setPlayerCount(players.count)
            } else if !advancingOptions.contains(numberOfAdvancePlayers ?? 0) {
                setGroupSize(numberOfGroupPlayers ?? 2)
            }
        }

        let players = self.players.enumerated().map { (index, name) -> Player in
            let photoData = self.playerPhotos[index]?.jpegData(compressionQuality: 0.7)
            let team = self.f1Teams.indices.contains(index) ? self.f1Teams[index] : ""
            return Player(name: name, team: team, photoData: photoData)
        }

        let userEmail = AuthService.shared.currentUser?.email
        let isF1 = selectedSport == "F1"
        let groups = calculateNumberOfGroups(for: players)

        // Konvertuj backgroundImage na Data
        let backgroundImageData = backgroundImage?.jpegData(compressionQuality: 0.8)

        let tournament = Tournament(
            name: self.tournamentName,
            owner: self.owner,
            sport: self.selectedSport ?? "",
            type: self.selectedType ?? "",
            groupNumber: self.groupNumber,
            numberOfAdvancePlayers: self.numberOfAdvancePlayers ?? 2,
            numberOfGroups: groups,
            playOFFMatches: self.playOFFMatches,
            riposeFinal: self.riposeFinal,
            riposeKnockOut: self.riposeKnockOut,
            riposeMatches: self.riposeMateches,
            numberOfRaces: isF1 ? Int(numberOfRaces) : nil,
            players: players,
            matches: [],
            table: [],
            settings: [],
            f1Race: [],
            f1TeamTable: [],
            f1PlayerTable: [],
            email: userEmail,
            createdDate: createdDate,
            backgroundImageData: backgroundImageData
        )

        let saved = isF1
            ? generateF1Standings(tournament: tournament, players: players)
            : generateStandardTournament(tournament: tournament, players: players)
        if saved { onSave() }
        return saved
    }
    
    // GENEROVANIE F1 STANDINGS (BEZ PRETEKOV)
    private func generateF1Standings(tournament: Tournament, players: [Player]) -> Bool {
        let driverStandings = players.map { F1PlayerTable(player: $0, tournament: tournament) }

        let teamStandings = Set(players.compactMap { $0.team }).filter { !$0.isEmpty }.map {
            F1TeamTable(teamName: $0, tournament: tournament)
        }

        guard let realm = RealmManager.shared.realm else { return false }
        do {
            try realm.write {
                tournament.f1PlayerTable.append(objectsIn: driverStandings)
                tournament.f1TeamTable.append(objectsIn: teamStandings)
                realm.add(tournament)
            }
            return true
        } catch {
            print("Failed to save F1 tournament: \(error)")
            return false
        }
    }
    
    // GENEROVANIE ŠTANDARDNÝCH TURNAJOV (PRE OSTATNÉ ŠPORTY)
    private func generateStandardTournament(tournament: Tournament, players: [Player]) -> Bool {
        var matches: [TournamentMatch] = []
        var table: [TournamentTable] = []

        switch selectedType {
        case "Round Robin":
            matches = generateRoundRobinMatches(players: players, tournament: tournament, riposeMatches: riposeMateches)
            table = players.map { TournamentTable(player: $0, tournament: tournament) }
        case "Single Elimination", "Double Elimination", "Playoff":
            matches = generateElimination(players: players, tournament: tournament)
            table = players.map { TournamentTable(player: $0, tournament: tournament) }
        case "Loser Bracket":
            matches = generateLoserBracket(players: players, tournament: tournament)
            table = players.map { TournamentTable(player: $0, tournament: tournament) }
        case "Group Stage and KO":
            let (gskoMatches, gskoTables) = generateGSKO(players: players, numberOfPlayersInGroup: self.numberOfGroupPlayers ?? 2, advancingPerGroup: self.numberOfAdvancePlayers ?? 2, tournament: tournament, riposeMatches: riposeMateches)
            matches = gskoMatches
            table = gskoTables
        default:
            break
        }

        let settings = TournamentSettings(tournament: tournament)

        guard let realm = RealmManager.shared.realm else { return false }
        do {
            try realm.write {
                tournament.matches.append(objectsIn: matches)
                tournament.table.append(objectsIn: table)
                tournament.settings.append(settings)
                realm.add(tournament)
            }
            return true
        } catch {
            print("Failed to save tournament: \(error)")
            return false
        }
    }
    
    var teamsPerGroupOptions: [Int] {
        let players = Int(numberOfPlayers)
        switch players {
        case 4:
            return [2]
        case 8:
            return [2, 4]
        case 16:
            return [2, 4, 8]
        case 32:
            return [4, 8, 16]
        case 64:
            return [8, 16]
        default:
            if players < 8 {
                return [2]
            } else if players < 16 {
                return [2, 4]
            } else if players < 32 {
                return [2, 4, 8]
            } else if players < 64 {
                return [4, 8, 16]
            } else {
                return [8, 16]
            }
        }
    }
    var advancingOptions: [Int] {
        let key = numberOfGroupPlayers ?? teamsPerGroupOptions.first ?? 1
        return advanceTeams[key] ?? [1]
    }
}
