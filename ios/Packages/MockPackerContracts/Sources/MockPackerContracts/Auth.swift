import Foundation

public struct SignedInUser: Equatable, Sendable, Identifiable {
    public let id: UUID
    public var email: String?
    public init(id: UUID, email: String?) { self.id = id; self.email = email }
}
public enum IdentityProvider: String, CaseIterable, Sendable { case apple, google }
public enum SignUpResult: Equatable, Sendable {
    case signedIn(SignedInUser)
    case confirmationEmailSent
}

/// Mirrors the SwiftUI shell's AuthClient. Data supplies the secure live adapter.
public protocol AuthClient: Sendable {
    func restoreSession() async throws -> SignedInUser?
    func signIn(email: String, password: String) async throws -> SignedInUser
    func signIn(with provider: IdentityProvider) async throws -> SignedInUser
    func signUp(email: String, password: String, displayName: String) async throws -> SignUpResult
    func sendMagicLink(to email: String) async throws
    func sendPasswordReset(to email: String) async throws
    func completeSignIn(from url: URL) async throws -> SignedInUser
    func updatePassword(to password: String) async throws
    /// Clear local session even when network is unavailable.
    func signOut() async throws
}

public enum AuthError: Error, Equatable, Sendable {
    case wrongEmailOrPassword, emailNotConfirmed, linkExpired, offline
    public var message: String {
        switch self {
        case .wrongEmailOrPassword: "That email and password don’t match an account."
        case .emailNotConfirmed: "Confirm your email first. Check your inbox for the link."
        case .linkExpired: "That link has expired or was already used. Request a new one."
        case .offline: "You appear to be offline. Check your connection and try again."
        }
    }
    public static func message(for error: any Error) -> String {
        (error as? AuthError)?.message ?? "Something went wrong. Please try again."
    }
}
