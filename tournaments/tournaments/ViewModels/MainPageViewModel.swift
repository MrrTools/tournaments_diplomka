import Foundation
import RealmSwift
import SwiftUI

class MainPageViewModel: ObservableObject {
    @Published var tournaments: [Tournament] = []
    
    private let realm = RealmManager.shared.realm

    init() {
        loadTournaments()
    }

    func loadTournaments() {
        guard let realm = realm else { return }
        tournaments = Array(realm.objects(Tournament.self))
    }

    func deleteTournament(tournament: Tournament) {
        guard let realm = realm else { return }

        try? realm.write {
            realm.delete(tournament.table)
            realm.delete(tournament.matches)
            realm.delete(tournament.players)
            realm.delete(tournament.settings)
            realm.delete(tournament.f1Race)
            realm.delete(tournament.f1TeamTable)
            realm.delete(tournament.f1PlayerTable)
            realm.delete(tournament)
        }

        loadTournaments()
    }
    
    @ViewBuilder
    func destinationView(for tournament: Tournament) -> some View {
        switch tournament.type {
        case "Round Robin":
            RoundRobinView(viewModel: TournamentGenerateModel(tournament: tournament))
            
        case "Single Elimination", "Double Elimination", "Playoff", "Loser Bracket":
            KnockoutView(viewModel: TournamentGenerateModel(tournament: tournament))
            
        case "Group Stage and KO":
            GSKOView(gskoVM: GSKOViewModel(viewModel: TournamentGenerateModel(tournament: tournament)))
            
        case "Championship":
            F1View(viewModel: F1ViewModel(tournament: tournament))
            
        default:
            Text("Unsupported tournament type")
        }
    }
}
