import Foundation

public struct SignedInUser: Equatable, Sendable, Identifiable {
    /// The Supabase user ID, which is what keeps web and iOS accounts the same.
    public let id: UUID
    public var email: String?

    public init(id: UUID, email: String?) {
        self.id = id
        self.email = email
    }
}

public enum IdentityProvider: String, CaseIterable, Sendable {
    case apple, google
}

public enum SignUpResult: Equatable, Sendable {
    case signedIn(SignedInUser)
    case confirmationEmailSent
}

/// What the app needs from sign-in.
///
/// Temporary home: when MockPackerContracts defines its auth protocol (issue #14),
/// the app adopts that one and this is deleted. The live version comes from
/// MockPackerData (issue #22), which also owns Keychain storage. It must use PKCE,
/// so that a sign-in link only works on the device that asked for it.
public protocol AuthClient: Sendable {
    /// The saved session, refreshed if needed. Nil when nobody is signed in.
    func restoreSession() async throws -> SignedInUser?
    func signIn(email: String, password: String) async throws -> SignedInUser
    /// Shows the provider's own sign-in sheet. Throws `CancellationError` if the person closes it.
    func signIn(with provider: IdentityProvider) async throws -> SignedInUser
    func signUp(email: String, password: String, displayName: String) async throws -> SignUpResult
    func sendMagicLink(to email: String) async throws
    func sendPasswordReset(to email: String) async throws
    /// Finishes sign-in from an email link.
    func completeSignIn(from url: URL) async throws -> SignedInUser
    func updatePassword(to password: String) async throws
    /// Must remove the saved session from this device even if the server can't be reached.
    func signOut() async throws
}

public enum AuthError: Error, Equatable {
    case wrongEmailOrPassword
    case emailNotConfirmed
    case linkExpired
    case offline

    public var message: String {
        switch self {
        case .wrongEmailOrPassword: "That email and password don’t match an account."
        case .emailNotConfirmed: "Confirm your email first. Check your inbox for the link."
        case .linkExpired: "That link has expired or was already used. Request a new one."
        case .offline: "You appear to be offline. Check your connection and try again."
        }
    }

    /// Unexpected errors get a general message, so server details never reach the screen.
    static func message(for error: any Error) -> String {
        (error as? AuthError)?.message ?? "Something went wrong. Please try again."
    }
}

/// Stands in for real accounts in preview builds. Nothing is sent anywhere, and the
/// sample account is forgotten when the app closes.
public actor PreviewAuthClient: AuthClient {
    public static let sampleUser = SignedInUser(
        id: UUID(uuidString: "00000000-0000-4000-8000-000000000001")!, email: "sample@example.com"
    )

    private var user: SignedInUser?

    public init() {}

    public func restoreSession() -> SignedInUser? { user }
    public func signIn(email: String, password: String) -> SignedInUser { signIn() }
    public func signIn(with provider: IdentityProvider) -> SignedInUser { signIn() }
    public func signUp(email: String, password: String, displayName: String) -> SignUpResult { .confirmationEmailSent }
    public func sendMagicLink(to email: String) {}
    public func sendPasswordReset(to email: String) {}
    public func completeSignIn(from url: URL) -> SignedInUser { signIn() }
    public func updatePassword(to password: String) {}
    public func signOut() { user = nil }

    private func signIn() -> SignedInUser {
        user = Self.sampleUser
        return Self.sampleUser
    }
}
