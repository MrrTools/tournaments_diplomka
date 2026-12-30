//
//  AboutView.swift
//  tournaments
//

import SwiftUI

/// Version of the app, a summary of the privacy policy and a way to get help.
struct AboutView: View {
    static let privacyPolicy = URL(string: "https://github.com/MrrTools/tournaments_diplomka/blob/main/PRIVACY.md")!
    static let support = URL(string: "https://github.com/MrrTools/tournaments_diplomka/issues")!

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    var body: some View {
        SheetScaffold(title: "About") {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Tournament Management").font(.display(34))
                    Text("Version \(version)").foregroundStyle(Theme.muted)
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text("Privacy").font(.title3.bold())
                    Text("Tournaments, player names and photos are stored only on this iPad. The app has no accounts, ads or tracking, and sends no data to us.")
                    Text("Deleting a tournament also deletes its players and photos.")
                        .foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()
                Link(destination: Self.privacyPolicy) {
                    Label("Privacy policy", systemImage: "hand.raised.fill")
                }
                .buttonStyle(SecondaryButtonStyle(fullWidth: true))
                Link(destination: Self.support) {
                    Label("Help and feedback", systemImage: "questionmark.circle.fill")
                }
                .buttonStyle(SecondaryButtonStyle(fullWidth: true))
            }
            .foregroundStyle(.white)
        }
    }
}
