//
//  F1RaceDialog.swift
//  tournaments
//
//  Created by Lukas Sarocky on 22.02.2025.
//

import SwiftUI

struct F1RaceDialogView: View {
    @Environment(\.dismiss) private var dismiss
    let viewModel: F1ViewModel
    let raceNumber: Int
    @State private var raceName = ""
    @State private var country = ""
    @State private var laps = 50
    @State private var date = Date()

    var body: some View {
        SheetScaffold(title: "Race \(raceNumber)") {
            VStack(spacing: 16) {
                TextField("Race name", text: $raceName).fieldStyle()
                TextField("Country", text: $country).fieldStyle()
                VStack(spacing: 14) {
                    Stepper("Laps: \(laps)", value: $laps, in: 1...100)
                    Divider()
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                }
                .card()
                Button("Create race") {
                    viewModel.addRace(name: raceName, country: country, laps: laps, date: date, raceNumber: raceNumber)
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle(fullWidth: true))
                .disabled(raceName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }
}

/// Optional facts about one driver in one race.
struct RaceEntryDetailsView: View {
    @Environment(\.dismiss) private var dismiss
    private let entry: F1Race
    private let viewModel: F1ViewModel
    @State private var startPosition: Int
    @State private var pitStops: Int
    @State private var fastestLap: String

    init(entry: F1Race, viewModel: F1ViewModel) {
        self.entry = entry
        self.viewModel = viewModel
        _startPosition = State(initialValue: entry.startPosition)
        _pitStops = State(initialValue: entry.pitStops)
        _fastestLap = State(initialValue: entry.fastestLap)
    }

    /// The standings read lap times only in the form minutes:seconds:milliseconds.
    private var isLapValid: Bool {
        fastestLap.isEmpty || fastestLap.wholeMatch(of: #/\d+:\d{1,2}:\d{1,3}/#) != nil
    }

    var body: some View {
        SheetScaffold(title: entry.player?.name ?? "Driver") {
            VStack(alignment: .leading, spacing: 16) {
                VStack(spacing: 14) {
                    Stepper("Start position: \(startPosition)", value: $startPosition, in: 0...64)
                    Divider()
                    Stepper("Pit stops: \(pitStops)", value: $pitStops, in: 0...20)
                }
                .card()
                Text("Fastest lap").font(.headline)
                TextField("1:15:836", text: $fastestLap)
                    .keyboardType(.numbersAndPunctuation)
                    .fieldStyle()
                if !isLapValid {
                    Text("Write the time as minutes:seconds:milliseconds, for example 1:15:836.")
                        .foregroundStyle(.red)
                }
                Button("Save details") {
                    viewModel.updateRace(entry, pitStops: pitStops, fastestLap: fastestLap, startPosition: startPosition)
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle(fullWidth: true))
                .disabled(!isLapValid)
            }
        }
    }
}
