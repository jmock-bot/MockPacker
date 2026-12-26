import Foundation
import MockPackerContracts
import Observation

public enum AppTab: String, Hashable, Sendable, CaseIterable {
    case home, trips, packing, days, group
}

/// App-wide state: who is signed in, which tab is open and any waiting invitation.
/// Trip data does not belong here; feature packages get it from their services.
@MainActor @Observable
public final class AppModel {
    public enum Session: Equatable {
        case restoring
        /// The saved session couldn't be checked, for example while offline.
        case restoreFailed(message: String)
        case signedOut
        /// Signed in through a reset link; a new password is required first.
        case choosingPassword(SignedInUser)
        case signedIn(SignedInUser)
    }

    public private(set) var session = Session.restoring
    public private(set) var isWorking = false
    /// Shown on the current sign-in screen.
    public private(set) var errorMessage: String?
    public private(set) var noticeMessage: String?

    public var selectedTab = AppTab.home
    /// Kept while someone signs in, so that opening an invitation first still works.
    public private(set) var pendingInvite: InviteCode?

    /// The "Continue with" buttons to offer. Only list what the server has set up.
    public let identityProviders: [IdentityProvider]

    private let auth: any AuthClient
    private let urlScheme: String
    /// An email link that arrived before the saved session was checked.
    private var waitingLink: URL?

    public init(auth: any AuthClient, urlScheme: String, identityProviders: [IdentityProvider] = IdentityProvider.allCases) {
        self.auth = auth
        self.identityProviders = identityProviders
        self.urlScheme = urlScheme
    }

    // MARK: Session

    /// Call at launch, and again to retry after `restoreFailed`.
    public func restoreSession() async {
        switch session {
        case .restoring, .restoreFailed: session = .restoring
        case .signedOut, .choosingPassword, .signedIn: return
        }
        do {
            session = try await auth.restoreSession().map(Session.signedIn) ?? .signedOut
        } catch {
            session = .restoreFailed(message: AuthError.message(for: error))
            return
        }
        if let link = waitingLink {
            waitingLink = nil
            await open(link)
        }
    }

    /// Call when the app returns to the foreground: the session may have ended elsewhere.
    public func refreshSession() async {
        guard case .signedIn(let user) = session, !isWorking else { return }
        let current: SignedInUser?
        do {
            current = try await auth.restoreSession()
        } catch {
            return // Being offline is not a reason to sign someone out.
        }
        guard session == .signedIn(user) else { return }
        if let current {
            if current.id != user.id { selectedTab = .home }
            session = .signedIn(current)
        } else {
            endSession()
        }
    }

    public func signIn(email: String, password: String) async {
        await perform { [auth] in
            let user = try await auth.signIn(email: email.trimmed, password: password)
            self.session = .signedIn(user)
        }
    }

    public func signIn(with provider: IdentityProvider) async {
        await perform { [auth] in
            self.session = .signedIn(try await auth.signIn(with: provider))
        }
    }

    public func signUp(email: String, password: String, displayName: String) async {
        await perform { [auth] in
            switch try await auth.signUp(email: email.trimmed, password: password, displayName: displayName.trimmed) {
            case .signedIn(let user): self.session = .signedIn(user)
            case .confirmationEmailSent: self.noticeMessage = "Check your email to confirm your account."
            }
        }
    }

    public func sendMagicLink(to email: String) async {
        await perform { [auth] in
            try await auth.sendMagicLink(to: email.trimmed)
            self.noticeMessage = "Check your email for a sign-in link. Open it on this iPhone."
        }
    }

    /// The wording doesn't reveal whether the address has an account.
    public func sendPasswordReset(to email: String) async {
        await perform { [auth] in
            try await auth.sendPasswordReset(to: email.trimmed)
            self.noticeMessage = "If that address has an account, a reset link is on its way. Open it on this iPhone."
        }
    }

    public func choosePassword(_ password: String) async {
        guard case .choosingPassword(let user) = session else { return }
        await perform { [auth] in
            try await auth.updatePassword(to: password)
            self.session = .signedIn(user)
        }
    }

    public func signOut() async {
        await perform { [auth] in
            // The client clears this device either way, so the app always signs out.
            defer { self.endSession() }
            try? await auth.signOut()
        }
    }

    public func clearMessages() {
        errorMessage = nil
        noticeMessage = nil
    }

    private func endSession() {
        session = .signedOut
        selectedTab = .home
        pendingInvite = nil
    }

    private func perform(_ work: @MainActor () async throws -> Void) async {
        guard !isWorking else { return }
        isWorking = true
        clearMessages()
        defer { isWorking = false }
        do {
            try await work()
        } catch is CancellationError {
        } catch {
            errorMessage = AuthError.message(for: error)
        }
    }

    // MARK: Links

    public func open(_ url: URL) async {
        switch DeepLink(url, scheme: urlScheme) {
        case .invite(let code):
            pendingInvite = code
        case .signIn(let url):
            await finishSignIn(from: url) { .signedIn($0) }
        case .passwordReset(let url):
            await finishSignIn(from: url) { .choosingPassword($0) }
        case nil:
            break
        }
    }

    public func dismissInvite() { pendingInvite = nil }

    private func finishSignIn(from url: URL, then next: (SignedInUser) -> Session) async {
        // A link must never switch the account of someone who is already signed in,
        // so it waits until that is known.
        switch session {
        case .signedIn, .choosingPassword: return
        case .restoring, .restoreFailed: waitingLink = url; return
        case .signedOut: break
        }
        await perform { [auth] in
            self.session = next(try await auth.completeSignIn(from: url))
        }
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
