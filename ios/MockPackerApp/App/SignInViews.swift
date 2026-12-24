import MockPackerContracts
import MockPackerShell
import SwiftUI

/// The same minimum as the website.
private let minimumPasswordLength = 8

// Use the adaptive label color rather than the very faint default field prompt.
private func fieldPrompt(_ title: LocalizedStringKey) -> Text {
    Text(title).foregroundColor(.primary.opacity(0.7))
}

struct SignInView: View {
    private enum Page: Hashable { case createAccount, emailLink, resetPassword }

    @Environment(AppModel.self) private var model
    @State private var path: [Page] = []
    @State private var email = ""
    @State private var password = ""

    var body: some View {
        NavigationStack(path: $path) {
            Form {
                if model.pendingInvite != nil {
                    Label("Sign in to open your trip invitation.", systemImage: "envelope.open")
                }
                Section {
                    EmailField(email: $email)
                    SecureField("Password", text: $password, prompt: fieldPrompt("Password"))
                        .textContentType(.password)
                        .submitLabel(.go)
                        .onSubmit(signIn)
                }
                Section {
                    SubmitButton(title: "Sign in", isReady: isReady, action: signIn)
                    MessageRow()
                }
                Section {
                    ForEach(IdentityProvider.allCases, id: \.self) { provider in
                        Button("Continue with \(provider.rawValue.capitalized)") {
                            Task { await model.signIn(with: provider) }
                        }
                    }
                    NavigationLink("Email me a sign-in link", value: Page.emailLink)
                }
                Section {
                    NavigationLink("Create an account", value: Page.createAccount)
                    NavigationLink("Forgot your password?", value: Page.resetPassword)
                }
            }
            .disabled(model.isWorking)
            .navigationTitle("MockPacker")
            .navigationDestination(for: Page.self) { page in
                switch page {
                case .createAccount: CreateAccountView(email: $email)
                case .emailLink:
                    EmailRequestView(title: "Sign-in link", button: "Send link", email: $email) { await model.sendMagicLink(to: $0) }
                case .resetPassword:
                    EmailRequestView(title: "Reset password", button: "Send reset link", email: $email) { await model.sendPasswordReset(to: $0) }
                }
            }
        }
        .onChange(of: path) { model.clearMessages() }
    }

    private var isReady: Bool { !email.isEmpty && !password.isEmpty }

    private func signIn() {
        guard isReady else { return }
        Task { await model.signIn(email: email, password: password) }
    }
}

private struct CreateAccountView: View {
    @Environment(AppModel.self) private var model
    @Binding var email: String
    @State private var name = ""
    @State private var password = ""

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $name, prompt: fieldPrompt("Name")).textContentType(.name)
                EmailField(email: $email)
                SecureField("Password", text: $password, prompt: fieldPrompt("Password")).textContentType(.newPassword)
            } footer: {
                Text("Your trip group sees your name. Use at least \(minimumPasswordLength) characters for your password.")
            }
            Section {
                SubmitButton(title: "Create account", isReady: isReady) {
                    Task { await model.signUp(email: email, password: password, displayName: name) }
                }
                MessageRow()
            }
        }
        .disabled(model.isWorking)
        .navigationTitle("Create account")
    }

    private var isReady: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && !email.isEmpty && password.count >= minimumPasswordLength
    }
}

private struct EmailRequestView: View {
    @Environment(AppModel.self) private var model
    let title: String
    let button: String
    @Binding var email: String
    let send: (String) async -> Void

    var body: some View {
        Form {
            Section { EmailField(email: $email) }
            Section {
                SubmitButton(title: button, isReady: !email.isEmpty) { Task { await send(email) } }
                MessageRow()
            }
        }
        .disabled(model.isWorking)
        .navigationTitle(title)
    }
}

/// Opened by a password reset link.
struct NewPasswordView: View {
    @Environment(AppModel.self) private var model
    @State private var password = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("New password", text: $password, prompt: fieldPrompt("New password")).textContentType(.newPassword)
                } footer: {
                    Text("Use at least \(minimumPasswordLength) characters.")
                }
                Section {
                    SubmitButton(title: "Save password", isReady: password.count >= minimumPasswordLength) {
                        Task { await model.choosePassword(password) }
                    }
                    MessageRow()
                }
                Section {
                    Button("Cancel and sign out", role: .cancel) { Task { await model.signOut() } }
                }
            }
            .disabled(model.isWorking)
            .navigationTitle("Choose a new password")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

// MARK: Shared pieces

private struct EmailField: View {
    @Binding var email: String

    var body: some View {
        TextField("Email", text: $email, prompt: fieldPrompt("Email"))
            .textContentType(.username)
            .keyboardType(.emailAddress)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
    }
}

private struct SubmitButton: View {
    @Environment(AppModel.self) private var model
    let title: String
    let isReady: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title).bold()
                Spacer()
                if model.isWorking { ProgressView() }
            }
        }
        .buttonStyle(SubmitRowStyle())
        .disabled(!isReady)
    }
}

private struct SubmitRowStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .foregroundStyle(isEnabled ? Color.accentColor : Color.primary.opacity(0.7))
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

private struct MessageRow: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Group {
            if let error = model.errorMessage {
                Label(error, systemImage: "exclamationmark.triangle")
            } else if let notice = model.noticeMessage {
                Label(notice, systemImage: "checkmark.circle")
            }
        }
        .onChange(of: model.errorMessage ?? model.noticeMessage) { _, message in
            guard let message else { return }
            AccessibilityNotification.Announcement(message).post()
        }
    }
}
