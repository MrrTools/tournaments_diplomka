import SwiftUI
import RealmSwift

struct GSKOView: View {
    @StateObject private var gskoVM: GSKOViewModel

    init(gskoVM: @autoclosure @escaping () -> GSKOViewModel) {
        _gskoVM = StateObject(wrappedValue: gskoVM())
    }

    var body: some View {
        GSKOContent(gskoVM: gskoVM, viewModel: gskoVM.viewModel)
    }
}

private struct GSKOContent: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @ObservedObject var gskoVM: GSKOViewModel
    @ObservedObject var viewModel: TournamentGenerateModel
    @State private var scoreTarget: ScoreTarget?
    @State private var showSettings = false

    private var tournament: Tournament { viewModel.tournament }
    private var group: Int { gskoVM.selectedGroupIndex + 1 }

    var body: some View {
        VStack(spacing: 16) {
            if gskoVM.showHideComponets {
                Picker("Stage", selection: $gskoVM.showKnockoutStage) {
                    Text("Group Stage").tag(false)
                    Text("Knockout Stage").tag(true)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 480)
            }
            if gskoVM.showKnockoutStage {
                BracketView(viewModel: viewModel) { scoreTarget = $0 }
            } else {
                groupStage
            }
        }
        .tournamentScreen(viewModel, scoreTarget: $scoreTarget, showSettings: $showSettings)
        .onAppear {
            gskoVM.checkIfKnockoutStageExists()
            gskoVM.showKnockoutStage = gskoVM.showHideComponets
        }
    }

    private var groupStage: some View {
        let controls = horizontalSizeClass == .compact
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(spacing: 16))
        return VStack(spacing: 16) {
            controls {
                ChipBar(
                    items: (0..<(tournament.numberOfGroups ?? 4)).map { ($0, "Group \(Self.letter($0))") },
                    selection: $gskoVM.selectedGroupIndex
                )
                if !gskoVM.showHideComponets {
                    Button("Start knockout stage") { gskoVM.proceedAfterAllResults() }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(!gskoVM.allResultsFilled)
                }
            }
            TwoPane(leadingTitle: "Table", trailingTitle: "Matches") {
                LeaderBoardView(
                    table: viewModel.table.filter { $0.groupIndex == group },
                    viewModel: viewModel,
                    advancing: tournament.numberOfAdvancePlayers
                )
            } trailing: {
                MatchesView(viewModel: viewModel, matches: viewModel.matches.filter { $0.groupIndex == group }) {
                    scoreTarget = ScoreTarget(match: $0)
                }
                .id(group)
            }
        }
    }

    private static func letter(_ index: Int) -> String {
        UnicodeScalar(65 + index).map { String(Character($0)) } ?? String(index + 1)
    }
}
