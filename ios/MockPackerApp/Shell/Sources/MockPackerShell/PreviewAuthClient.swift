import Foundation
import MockPackerContracts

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
