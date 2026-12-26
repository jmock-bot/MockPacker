import MockPackerContracts
import MockPackerShell
import MockPackerUIStyle
import SwiftUI

/// The same minimum as the website.
private let minimumPasswordLength = 8

// Use the documented secondary ink so prompts stay above 4.5:1 on the canvas.
private func fieldPrompt(_ title: LocalizedStringKey) -> Text {
    Text(title).foregroundColor(MPColors.inkSoft)
}

struct SignInView: View {
    private enum Page: Hashable { case createAccount, emailLink, resetPassword }

    @Environment(AppModel.self) private var model
    @State private var path: [Page] = []
    @State private var email = ""
    @State private var password = ""

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                brandHeader
                    .padding(.horizontal, MPSpacing.gutter)
                    .padding(.top, MPSpacing.md)
                Form {
                    if model.pendingInvite != nil {
                        Label("Sign in to open your trip invitation.", systemImage: "envelope.open")
                            .mpFont(.body)
                            .foregroundStyle(MPColors.ink)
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
                            .mpFont(.body, weight: .semibold)
                            .frame(minHeight: MPSpacing.minTouchTarget)
                        }
                        NavigationLink("Email me a sign-in link", value: Page.emailLink)
                            .frame(minHeight: MPSpacing.minTouchTarget)
                    }
                    Section {
                        NavigationLink("Create an account", value: Page.createAccount)
                            .frame(minHeight: MPSpacing.minTouchTarget)
                        NavigationLink("Forgot your password?", value: Page.resetPassword)
                            .frame(minHeight: MPSpacing.minTouchTarget)
                    }
                }
                .disabled(model.isWorking)
            }
            .navigationTitle("MockPacker")
            .navigationBarTitleDisplayMode(.inline)
            .signInChrome()
            // The header already shows the name, and bar titles don't grow with Dynamic Type.
            .toolbar(.hidden, for: .navigationBar)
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

    private var brandHeader: some View {
        VStack(spacing: MPSpacing.xs) {
            Image(systemName: "suitcase.fill")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(MPColors.onAccent)
                .frame(width: 56, height: 56)
                .background(MPColors.accent, in: RoundedRectangle(cornerRadius: MPRadius.md, style: .continuous))
                .accessibilityHidden(true)
            Text("MockPacker")
                .mpFont(.display)
                .foregroundStyle(MPColors.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text("Turning group chats into group trips.")
                .mpFont(.body)
                .foregroundStyle(MPColors.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, MPSpacing.sm)
        .background(MPColors.canvasBase)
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
                    .foregroundStyle(MPColors.inkSoft)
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
        .signInChrome()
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
        .signInChrome()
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
                        .foregroundStyle(MPColors.inkSoft)
                }
                Section {
                    SubmitButton(title: "Save password", isReady: password.count >= minimumPasswordLength) {
                        Task { await model.choosePassword(password) }
                    }
                    MessageRow()
                }
                Section {
                    Button("Cancel and sign out", role: .cancel) { Task { await model.signOut() } }
                        .frame(minHeight: MPSpacing.minTouchTarget)
                }
            }
            .disabled(model.isWorking)
            .navigationTitle("Choose a new password")
            .navigationBarTitleDisplayMode(.inline)
            .signInChrome()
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
        MPButton(
            title,
            variant: .primary,
            fullWidth: true,
            isLoading: model.isWorking,
            action: action
        )
        .disabled(!isReady || model.isWorking)
        .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
        .listRowBackground(Color.clear)
    }
}

private struct MessageRow: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Group {
            if let error = model.errorMessage {
                MPWarningBanner(error, tone: .danger)
            } else if let notice = model.noticeMessage {
                MPWarningBanner(notice, tone: .info, systemImage: "checkmark.circle")
            }
        }
        .onChange(of: model.errorMessage ?? model.noticeMessage) { _, message in
            guard let message else { return }
            AccessibilityNotification.Announcement(message).post()
        }
    }
}

private extension View {
    func signInChrome() -> some View {
        self
            .tint(MPColors.accent)
            .scrollContentBackground(.hidden)
            .background(MPColors.canvasBase.ignoresSafeArea())
            .toolbarBackground(MPColors.canvasBase, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
    }
}
