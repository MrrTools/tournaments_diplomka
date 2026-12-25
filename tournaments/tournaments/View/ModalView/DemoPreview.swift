import SwiftUI
import RealmSwift

/// TEMPORARY: seeds sample data and opens one screen so that CI can take pictures.
struct DemoPreview: View {
    let screen: String
    @State private var tournament: Tournament?

    var body: some View {
        content.tint(Theme.accent).onAppear { if tournament == nil { tournament = seed() } }
    }

    @ViewBuilder private var content: some View {
        if screen == "login" { LoginView() }
        else if screen == "new" { NavigationStack { NewTournamentView(viewModel: NewTournamentViewModel(onSave: {})) } }
        else if let tournament {
            switch screen {
            case "home": MainPageView(showPublicTournaments: true)
            case "score": EditModalDialogView(target: ScoreTarget(match: tournament.matches[4]), isTennis: false, onSave: { _, _, _, _, _, _ in })
            case "tennis": EditModalDialogView(target: ScoreTarget(match: tournament.matches[0]), isTennis: true, onSave: { _, _, _, _, _, _ in })
            default: NavigationStack { MainPageViewModel(showPublicTournaments: true).destinationView(for: tournament) }
            }
        } else { ProgressView() }
    }

    private func make(_ name: String, _ sport: String, _ type: String, _ names: [String], setup: (NewTournamentViewModel) -> Void = { _ in }) -> Tournament {
        let model = NewTournamentViewModel(onSave: {})
        model.select(sport: sport); model.select(type: type)
        model.setPlayerCount(names.count)
        model.players = names
        model.f1Teams = names.enumerated().map { ["Red team", "Blue team", "Green team"][$0.offset % 3] }
        model.tournamentName = name; model.owner = "Lukas"
        setup(model)
        model.saveTournament()
        return RealmManager.shared.realm!.objects(Tournament.self).filter("name == %@", name).first!
    }

    private func seed() -> Tournament {
        let realm = RealmManager.shared.realm!
        try! realm.write { realm.deleteAll() }
        let teams = ["Comets", "Falcons", "Wolves", "Rockets", "Eagles", "Storm", "Tigers", "Hawks"]
        let people = ["Martin", "Eva", "Thomas", "Jane", "Philip", "Lucy", "Peter", "Susan"]
        let league = make("City League", "Football", "Round Robin", Array(teams.prefix(6)))
        let groups = make("Christmas Cup", "Football", "Group Stage and KO", teams)
        let tennis = make("Tennis Open", "Tennis", "Single Elimination", people)
        let losers = make("Hockey Night", "Hockey", "Loser Bracket", teams)
        let f1 = make("F1 League", "F1", "Championship", Array(people.prefix(6))) { $0.numberOfRaces = 10 }

        func play(_ t: Tournament, _ count: Int, sets: String = "") {
            let model = TournamentGenerateModel(tournament: t)
            let scores = [(2, 1), (0, 3), (1, 0), (2, 4), (3, 1), (1, 2)]
            for i in 0..<count {
                guard let match = t.nextMatch else { return }
                let s = sets.isEmpty ? scores[i % 6] : (i % 2 == 0 ? (2, 0) : (0, 2))
                let text = sets.isEmpty ? "" : (i % 2 == 0 ? "6:3;6:4" : "4:6;2:6")
                model.updateMatchScore(match: match, player1Score: s.0, player2Score: s.1, setsString: text, rematchFlag: 0, koFlag: true)
            }
        }
        let double = make("Double Cup", "Football", "Double Elimination", Array(teams.prefix(4)))
        let playoff = make("Winter Playoff", "Hockey", "Playoff", teams)
        play(playoff, 5)
        let doubleModel = TournamentGenerateModel(tournament: double)
        if let match = double.nextMatch {
            for leg in 0...1 { doubleModel.updateMatchScore(match: match, player1Score: 2, player2Score: leg, setsString: "", rematchFlag: leg, koFlag: false) }
        }
        play(league, 7); play(groups, 12); play(tennis, screen == "champion" ? 7 : 5, sets: "y"); play(losers, 7)
        let f1Model = F1ViewModel(tournament: f1)
        for n in 1...2 {
            f1Model.addRace(name: ["Monza", "Spa"][n - 1], country: ["Italy", "Belgium"][n - 1], laps: 50, date: Date(), raceNumber: n)
            if n == 1 { f1Model.saveRaceOrder(finishers: f1Model.races.filter { $0.raceNumber == n }, retired: []) }
        }
        switch screen {
        case "group", "knockout":
            if screen == "knockout" { GSKOViewModel(viewModel: TournamentGenerateModel(tournament: groups)).proceedAfterAllResults() }
            return groups
        case "double": return double
        case "playoff": return playoff
        case "bracket", "champion", "tennis": return tennis
        case "losers": return losers
        case "f1": return f1
        default: return league
        }
    }
}
