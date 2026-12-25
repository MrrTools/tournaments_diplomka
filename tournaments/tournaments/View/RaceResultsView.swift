import SwiftUI
import RealmSwift

/// Finishing order of one race. Drivers are dragged into place and saved together.
struct RaceResultsView: View {
    @ObservedObject var viewModel: F1ViewModel
    @State private var selectedRace = 1
    @State private var order: [F1Race] = []
    @State private var retired: Set<ObjectId> = []
    @State private var showNewRace = false
    @State private var detailEntry: F1Race?

    private var raceCount: Int { max(1, viewModel.tournament.numberOfRaces ?? 1) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ChipBar(items: (1...raceCount).map { ($0, "Race \($0)") }, selection: $selectedRace)
            if let race = viewModel.getRace(for: selectedRace) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(race.name).font(.display(32)).lineLimit(1).minimumScaleFactor(0.6)
                    Text("\(race.country.isEmpty ? "" : race.country + ", ")\(race.laps) laps, \(race.date.formatted(date: .abbreviated, time: .omitted))")
                        .foregroundStyle(Theme.muted)
                    Text("Drag the drivers into the order they finished in.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                }
                resultList
                Button("Save result", action: save)
                    .buttonStyle(PrimaryButtonStyle(fullWidth: true))
            } else {
                newRace
            }
        }
        .onAppear {
            // Opens the first race without a saved result.
            selectedRace = (1...raceCount).first { number in
                !viewModel.races.contains { $0.raceNumber == number && Self.finish(of: $0) != nil }
            } ?? raceCount
            loadOrder()
        }
        .onChange(of: selectedRace) { loadOrder() }
        .sheet(isPresented: $showNewRace, onDismiss: loadOrder) {
            F1RaceDialogView(viewModel: viewModel, raceNumber: selectedRace)
        }
        .sheet(item: $detailEntry) { entry in
            RaceEntryDetailsView(entry: entry, viewModel: viewModel)
        }
    }

    private var newRace: some View {
        VStack(spacing: 16) {
            Image(systemName: "flag.checkered")
                .font(.system(size: 60))
                .foregroundStyle(Theme.accent)
            Text("Race \(selectedRace) is not set up yet").font(.title3.bold())
            Button("Set up race") { showNewRace = true }
                .buttonStyle(PrimaryButtonStyle())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var resultList: some View {
        List {
            ForEach(Array(order.enumerated()), id: \.element._id) { index, entry in
                row(index + 1, entry)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
            }
            .onMove { order.move(fromOffsets: $0, toOffset: $1) }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.editMode, .constant(.active))
    }

    private func row(_ position: Int, _ entry: F1Race) -> some View {
        let isRetired = retired.contains(entry._id)
        return HStack(spacing: 12) {
            Text(isRetired ? "DNF" : "\(position)")
                .font(.display(isRetired ? 20 : 30))
                .foregroundStyle(isRetired ? Theme.muted : Theme.accent)
                .frame(width: 40, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.player?.name ?? "TBD").font(.headline)
                Text(entry.player?.team ?? "").font(.subheadline).foregroundStyle(Theme.muted)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            Menu {
                Button("Details", systemImage: "info.circle") { detailEntry = entry }
                Button(isRetired ? "Finished the race" : "Did not finish", systemImage: "flag.slash") {
                    toggleRetired(entry)
                }
            } label: {
                Image(systemName: "ellipsis.circle").font(.title3).frame(width: 44, height: 44)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Options for \(entry.player?.name ?? "driver")")
        }
        .foregroundStyle(.white)
    }

    /// Same rule as in the standings: `finished` wins over `position`.
    private static func finish(of race: F1Race) -> Int? {
        Int(race.finished) ?? race.position
    }

    private func loadOrder() {
        let entries = viewModel.races.filter { $0.raceNumber == selectedRace }
        retired = Set(entries.filter { $0.finished == "DNF" }.map { $0._id })
        order = entries.sorted { rank($0) < rank($1) }
    }

    private func rank(_ race: F1Race) -> Int {
        retired.contains(race._id) ? Int.max : (Self.finish(of: race) ?? Int.max - 1)
    }

    /// Retired drivers are kept at the end of the list.
    private func toggleRetired(_ entry: F1Race) {
        if retired.remove(entry._id) == nil { retired.insert(entry._id) }
        order = order.filter { !retired.contains($0._id) } + order.filter { retired.contains($0._id) }
    }

    private func save() {
        viewModel.saveRaceOrder(
            finishers: order.filter { !retired.contains($0._id) },
            retired: order.filter { retired.contains($0._id) }
        )
        loadOrder()
    }
}
