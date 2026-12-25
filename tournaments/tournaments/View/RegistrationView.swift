//
//  RegistrationView.swift
//  tournaments
//
//  Created by Lukas Sarocky on 27.02.2025.
//

import SwiftUI

struct RegistrationView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var email: String = ""
    @State private var password: String = ""
    @State private var confirmPassword: String = ""
    @State private var errorMessage: String?

    var body: some View {
        WelcomeLayout {
            VStack(alignment: .leading, spacing: 14) {
                Text("Register").font(.title.bold())

                TextField("Email", text: $email)
                    .textContentType(.username)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .fieldStyle()

                SecureField("Password", text: $password)
                    .textContentType(.newPassword)
                    .fieldStyle()

                SecureField("Confirm Password", text: $confirmPassword)
                    .textContentType(.newPassword)
                    .fieldStyle()

                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }

                Button("Register", action: register)
                    .buttonStyle(PrimaryButtonStyle(fullWidth: true))
                    .padding(.top, 6)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private func register() {
        AuthService.shared.registerUser(email: email, password: password, confirmPassword: confirmPassword) { success, error in
            if success {
                dismiss()
            } else {
                errorMessage = error
            }
        }
    }
}
