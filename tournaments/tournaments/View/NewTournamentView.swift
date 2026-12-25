//
//  NewTournamentView.swift
//  tournaments
//

import SwiftUI

struct NewTournamentView: View {
    private enum Step: Int, CaseIterable {
        case format, players, details

        var title: String {
            switch self {
            case .format: return "Format"
            case .players: return "Players"
            case .details: return "Details"
            }
        }
    }

    private struct PhotoRequest: Identifiable {
        let id = UUID()
        let playerIndex: Int?   // nil means the tournament background
        let source: UIImagePickerController.SourceType
    }

    @StateObject private var viewModel: NewTournamentViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var step = Step.format
    @State private var photoRequest: PhotoRequest?
    /// Errors are shown only after the user tries to continue.
    @State private var showErrors = false
    @State private var saveFailed = false

    init(viewModel: @autoclosure @escaping () -> NewTournamentViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel())
    }

    private var isChampionship: Bool { viewModel.selectedType == "Championship" }
    private var playerCount: Int { Int(viewModel.numberOfPlayers) }

    var body: some View {
        VStack(spacing: 0) {
            stepBar
            ScrollView {
                Group {
                    switch step {
                    case .format: formatStep
                    case .players: playersStep
                    case .details: detailsStep
                    }
                }
                .frame(maxWidth: 1000, alignment: .leading)
                .padding(28)
                .frame(maxWidth: .infinity)
            }
            .id(step)
            footer
        }
        .background(Theme.background)
        .foregroundStyle(.white)
        .navigationTitle("New tournament")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if viewModel.selectedSport == nil { viewModel.select(sport: "Football") }
            if let demo = ProcessInfo.processInfo.environment["DEMO_STEP"], !demo.isEmpty { // TEMPORARY
                viewModel.select(type: "Group Stage and KO"); viewModel.setPlayerCount(8)
                step = demo == "players" ? .players : .details
            }
        }
        .alert("The tournament could not be created", isPresented: $saveFailed) {
            Button("OK") {}
        } message: {
            Text("Check the format and the number of players, then try again.")
        }
        .sheet(item: $photoRequest) { request in
            ImagePicker(
                selectedImage: request.playerIndex.map { $viewModel.playerPhotos[$0] } ?? $viewModel.backgroundImage,
                sourceType: request.source
            )
        }
    }

    // MARK: - Steps and footer

    private var stepBar: some View {
        HStack(spacing: 12) {
            ForEach(Step.allCases, id: \.self) { item in
                VStack(alignment: .leading, spacing: 8) {
                    Capsule()
                        .fill(item.rawValue <= step.rawValue ? Theme.accent : Theme.raised)
                        .frame(height: 5)
                    Text(item.title)
                        .font(.subheadline.weight(item == step ? .bold : .regular))
                        .foregroundStyle(item == step ? .white : Theme.muted)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(item == step ? .isSelected : [])
            }
        }
        .frame(maxWidth: 1000)
        .padding(.horizontal, 28)
        .padding(.top, 16)
    }

    private var footer: some View {
        HStack(spacing: 14) {
            if let previous = Step(rawValue: step.rawValue - 1) {
                Button("Back") { move(to: previous) }
                    .buttonStyle(SecondaryButtonStyle())
            }
            if showErrors, let message = problem(in: step) {
                Text(message).foregroundStyle(.red)
            }
            Spacer()
            Button(step == .details ? "Create tournament" : "Continue", action: proceed)
                .buttonStyle(PrimaryButtonStyle())
        }
        .frame(maxWidth: 1000)
        .padding(.horizontal, 28)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .background(Theme.surface)
    }

    private func move(to newStep: Step) {
        showErrors = false
        step = newStep
    }

    private func proceed() {
        guard problem(in: step) == nil else {
            showErrors = true
            return
        }
        if let next = Step(rawValue: step.rawValue + 1) {
            move(to: next)
        } else {
            if viewModel.saveTournament() {
                dismiss()
            } else {
                saveFailed = true
            }
        }
    }

    private func isBlank(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func problem(in step: Step) -> String? {
        switch step {
        case .format:
            return viewModel.selectedType == nil ? "Choose a sport and a format." : nil
        case .players:
            if viewModel.players.contains(where: isBlank) { return "Fill in all player names." }
            if isChampionship && viewModel.f1Teams.contains(where: isBlank) {
                return "Fill in the team of every driver."
            }
            return nil
        case .details:
            if isBlank(viewModel.tournamentName) { return "Enter the tournament name." }
            return isBlank(viewModel.owner) ? "Enter the tournament owner." : nil
        }
    }

    // MARK: - Format

    private var formatStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Sport").font(.title2.bold())
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 14)], spacing: 14) {
                ForEach(viewModel.sportTypes.keys.sorted(), id: \.self) { sport in
                    let selected = viewModel.selectedSport == sport
                    Button { viewModel.select(sport: sport) } label: {
                        VStack(spacing: 10) {
                            Image(systemName: Labels.sportIcon(sport)).font(.system(size: 32))
                            Text(sport).font(.headline)
                        }
                        .frame(maxWidth: .infinity, minHeight: 112)
                        .background(selected ? Theme.accent : Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }

            Text("Format").font(.title2.bold()).padding(.top, 12)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 14)], spacing: 14) {
                ForEach(viewModel.sportTypes[viewModel.selectedSport ?? ""] ?? [], id: \.self) { type in
                    formatCard(type)
                }
            }
        }
    }

    private func formatCard(_ type: String) -> some View {
        let selected = viewModel.selectedType == type
        return Button { viewModel.select(type: type) } label: {
            HStack(spacing: 18) {
                Image(systemName: Labels.formatIcon(type))
                    .font(.system(size: 28))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 44)
                VStack(alignment: .leading, spacing: 4) {
                    Text(Labels.formatName(type)).font(.title3.bold())
                    Text(Labels.formatDescription(type))
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 0)
            }
            .multilineTextAlignment(.leading)
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: 100)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(selected ? Theme.accent : .clear, lineWidth: 3))
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: - Players

    private var playersStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Number of players").font(.title2.bold())
            ChipBar(
                items: viewModel.availableCounts.map { ($0, String($0)) },
                selection: Binding(get: { playerCount }, set: { viewModel.setPlayerCount($0) })
            )

            HStack {
                Text("Players").font(.title2.bold())
                Spacer()
                Text("Paste names, one per line").font(.subheadline).foregroundStyle(Theme.muted)
                PasteButton(payloadType: String.self) { texts in
                    let text = texts.joined(separator: "\n")
                    Task { @MainActor in fillNames(from: text) }
                }
                .tint(Theme.accent)
            }
            .padding(.top, 12)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: isChampionship ? 400 : 290), spacing: 14)], spacing: 14) {
                ForEach(0..<playerCount, id: \.self) { index in
                    playerRow(index)
                }
            }
        }
    }

    private func playerRow(_ index: Int) -> some View {
        HStack(spacing: 10) {
            Menu {
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button("Take photo", systemImage: "camera") {
                        photoRequest = PhotoRequest(playerIndex: index, source: .camera)
                    }
                }
                Button("Choose photo", systemImage: "photo") {
                    photoRequest = PhotoRequest(playerIndex: index, source: .photoLibrary)
                }
                if viewModel.playerPhotos[index] != nil {
                    Button("Remove photo", systemImage: "trash", role: .destructive) {
                        viewModel.playerPhotos[index] = nil
                    }
                }
            } label: {
                Group {
                    if let image = viewModel.playerPhotos[index] {
                        Image(uiImage: image).resizable().scaledToFill()
                    } else {
                        Image(systemName: "camera.fill").foregroundStyle(.white)
                    }
                }
                .frame(width: 44, height: 44)
                .background(Theme.accent.opacity(0.45))
                .clipShape(Circle())
            }
            .accessibilityLabel("Photo of player \(index + 1)")

            TextField("Player \(index + 1)", text: text(\.players, at: index))
                .fieldStyle()
            if isChampionship {
                TextField("Team", text: text(\.f1Teams, at: index))
                    .fieldStyle()
            }
        }
    }

    /// Binding that stays valid while the number of players changes.
    private func text(_ list: ReferenceWritableKeyPath<NewTournamentViewModel, [String]>, at index: Int) -> Binding<String> {
        Binding(
            get: { viewModel[keyPath: list][safe: index] ?? "" },
            set: { value in
                if viewModel[keyPath: list].indices.contains(index) { viewModel[keyPath: list][index] = value }
            }
        )
    }

    /// Puts pasted names into the empty places.
    private func fillNames(from text: String) {
        var names = text.components(separatedBy: .newlines).filter { !isBlank($0) }[...]
        for index in viewModel.players.indices where isBlank(viewModel.players[index]) {
            guard let name = names.popFirst() else { return }
            viewModel.players[index] = name.trimmingCharacters(in: .whitespaces)
        }
    }

    // MARK: - Details

    private var detailsStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 18)], spacing: 18) {
                labeled("Tournament name") {
                    TextField("Tournament name", text: $viewModel.tournamentName).fieldStyle()
                }
                labeled("Tournament owner") {
                    TextField("Tournament owner", text: $viewModel.owner).fieldStyle()
                }
            }
            rules
            backgroundPicture
        }
    }

    private func labeled<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var rules: some View {
        switch viewModel.selectedType {
        case "Round Robin":
            Toggle("Rematches", isOn: $viewModel.riposeMateches)
                .card()
        case "Group Stage and KO":
            VStack(alignment: .leading, spacing: 18) {
                labeled("Players in a group") {
                    ChipBar(
                        items: viewModel.teamsPerGroupOptions.map { ($0, String($0)) },
                        selection: Binding(get: { viewModel.numberOfGroupPlayers ?? 2 }, set: { viewModel.setGroupSize($0) })
                    )
                }
                labeled("Advancing from a group") {
                    ChipBar(
                        items: viewModel.advancingOptions.map { ($0, String($0)) },
                        selection: Binding(get: { viewModel.numberOfAdvancePlayers ?? 1 }, set: { viewModel.numberOfAdvancePlayers = $0 })
                    )
                }
                Divider()
                Toggle("Rematches in groups", isOn: $viewModel.riposeMateches)
                Toggle("Two legs in the knockout stage", isOn: $viewModel.riposeKnockOut)
                Toggle("Two legs in the final", isOn: $viewModel.riposeFinal)
            }
            .card()
        case "Playoff":
            labeled("Matches in a series") {
                ChipBar(
                    items: [3, 5, 7].map { ($0, "Best of \($0)") },
                    selection: Binding(get: { viewModel.playOFFMatches ?? 3 }, set: { viewModel.playOFFMatches = $0 })
                )
            }
            .card()
        case "Championship":
            Stepper(value: $viewModel.numberOfRaces, in: 3...30) {
                Text("Number of races: \(Int(viewModel.numberOfRaces))").font(.headline)
            }
            .card()
        default:
            EmptyView()
        }
    }

    private var backgroundPicture: some View {
        HStack(spacing: 18) {
            if let image = viewModel.backgroundImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 150, height: 96)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("Background picture").font(.headline)
                Text("Shown behind the tables and matches. Optional.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 0)
            Button(viewModel.backgroundImage == nil ? "Choose" : "Change") {
                photoRequest = PhotoRequest(playerIndex: nil, source: .photoLibrary)
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .card()
    }
}
