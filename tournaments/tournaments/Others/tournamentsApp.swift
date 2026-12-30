//
//  tournamentsApp.swift
//  tournaments
//
//  Created by Lukas Sarocky on 19.04.2024.
//

import SwiftUI
import RealmSwift

@main
struct tournamentsApp: SwiftUI.App {
    @StateObject private var realmManager = RealmManager.shared
    
    var body: some Scene {
        WindowGroup {
            Group {
                if realmManager.isInitialized,
                   let realm = realmManager.realm {
                    MainPageView()
                        .environment(\.realm, realm)
                } else {
                    SplashScreenView()
                }
            }
            .tint(Theme.accent)
            .preferredColorScheme(.dark)
        }
    }
}
