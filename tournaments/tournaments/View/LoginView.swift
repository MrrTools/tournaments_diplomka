//
//  LoginView.swift
//  tournaments
//
//  Created by Lukas Sarocky on 27.02.2025.
//

import SwiftUI

struct LoginView: View {
    /// Called when the user enters the app. The value says whether to show public tournaments only.
    var onEnter: (Bool) -> Void = { _ in }

    @State private var email: String = ""
    @State private var password: String = ""
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            WelcomeLayout {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Login").font(.title.bold())

                    TextField("Email", text: $email)
                        .textContentType(.username)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .fieldStyle()

                    SecureField("Password", text: $password)
                        .textContentType(.password)
                        .fieldStyle()

                    if let errorMessage {
                        Text(errorMessage).foregroundStyle(.red)
                    }

                    Button("Login", action: login)
                        .buttonStyle(PrimaryButtonStyle(fullWidth: true))
                        .padding(.top, 6)

                    Button("Continue without registration") { onEnter(true) }
                        .buttonStyle(SecondaryButtonStyle(fullWidth: true))

                    HStack {
                        Text("No account yet?").foregroundStyle(Theme.muted)
                        NavigationLink("Register") { RegistrationView() }
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                }
            }
        }
    }

    private func login() {
        AuthService.shared.loginUser(email: email, password: password) { success, error, _ in
            if success {
                onEnter(false)
            } else {
                errorMessage = error
            }
        }
    }
}

/// Trophy with bracket lines next to a form. Stacked where the window is narrow.
struct WelcomeLayout<Form: View>: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @ViewBuilder let form: Form

    var body: some View {
        GeometryReader { geometry in
            let sideBySide = horizontalSizeClass == .regular && geometry.size.width > geometry.size.height
            let layout = sideBySide
                ? AnyLayout(HStackLayout(spacing: 0))
                : AnyLayout(VStackLayout(spacing: 0))
            ScrollView {
                layout {
                    hero(size: sideBySide ? 190 : 120)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: sideBySide ? geometry.size.height : nil)
                        .padding(.vertical, 32)
                    form
                        .frame(maxWidth: 420)
                        .card(padding: 28)
                        .padding(24)
                        .frame(maxWidth: .infinity)
                }
                .frame(minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Theme.background)
        .foregroundStyle(.white)
    }

    private func hero(size: CGFloat) -> some View {
        VStack(spacing: 24) {
            HStack(spacing: 14) {
                PairConnector().stroke(Theme.accent, lineWidth: 6)
                    .frame(width: size * 0.45, height: size * 0.7)
                Image(systemName: "trophy.fill")
                    .font(.system(size: size))
                    .foregroundStyle(.white)
                PairConnector().stroke(Theme.accent, lineWidth: 6)
                    .frame(width: size * 0.45, height: size * 0.7)
                    .scaleEffect(x: -1)
            }
            .accessibilityHidden(true)
            Text("Tournament Management")
                .font(.display(size > 150 ? 52 : 38))
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 24)
    }
}
