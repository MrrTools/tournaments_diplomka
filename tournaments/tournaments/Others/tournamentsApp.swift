//
//  tournamentsApp.swift
//  tournaments
//
//  Created by Lukas Sarocky on 19.04.2024.
//
//application-0-hxrezkd

import SwiftUI
import RealmSwift

@main
struct tournamentsApp: SwiftUI.App {
    @StateObject private var realmManager = RealmManager.shared
    
    var body: some Scene {
        WindowGroup {
            if realmManager.isInitialized,
               let realm = realmManager.realm {
                Group {
                    if let screen = ProcessInfo.processInfo.environment["DEMO_SCREEN"] {
                        DemoPreview(screen: screen)
                    } else {
                        RootView()
                    }
                }
                    .preferredColorScheme(.dark)
                    .environment(\.realm, realm)
            } else {
                SplashScreenView()
            }
        }
    }
}

/// Switches between the login screen and the tournaments.
struct RootView: View {
    private enum Screen { case login, tournaments(publicOnly: Bool) }
    @State private var screen = Screen.login

    var body: some View {
        Group {
            switch screen {
            case .login:
                LoginView { publicOnly in screen = .tournaments(publicOnly: publicOnly) }
            case .tournaments(let publicOnly):
                MainPageView(showPublicTournaments: publicOnly) { screen = .login }
            }
        }
        .tint(Theme.accent)
    }
}
