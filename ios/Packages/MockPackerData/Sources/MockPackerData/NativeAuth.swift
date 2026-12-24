import Foundation
import MockPackerContracts

import enum Supabase.AuthError

/// The app supplies its interactive Apple/Google presentation. It completes
/// PKCE or nonce-bound sign-in via the same NativeSession, never a second project.
public actor NativeAuth: AuthClient {
  public typealias Present = @Sendable (IdentityProvider, NativeSession) async throws -> UUID
  private let session: NativeSession
  private let gateway: Gateway
  private let present: Present
  private var generation = UUID()
  private var busy = false
  private var signingOut = false
  public init(session: NativeSession, present: @escaping Present) {
    self.session = session
    gateway = Gateway(session: session)
    self.present = present
  }
  public func data() -> Gateway { gateway }
  private func perform<T: Sendable>(
    clearSessionOnCancel: Bool = false, _ work: @Sendable () async throws -> T
  ) async throws -> T {
    try Task.checkCancellation()
    guard !busy, !signingOut else { throw RepositoryError.conflict }
    busy = true
    defer { busy = false }
    let ticket = generation
    do {
      let value = try await work()
      if ticket != generation || Task.isCancelled {
        if clearSessionOnCancel || ticket != generation {
          await gateway.invalidate()
          try? await session.logout()
        }
        throw CancellationError()
      }
      return value
    } catch {
      if ticket != generation || error is CancellationError || Task.isCancelled {
        if clearSessionOnCancel, ticket == generation {
          await gateway.invalidate()
          try? await session.logout()
        }
        throw CancellationError()
      }
      if let safe = error as? RepositoryError { throw safe }
      if let sdk = error as? Supabase.AuthError {
        switch sdk.errorCode {
        case .emailNotConfirmed: throw MockPackerContracts.AuthError.emailNotConfirmed
        case .invalidCredentials: throw MockPackerContracts.AuthError.wrongEmailOrPassword
        case .otpExpired: throw MockPackerContracts.AuthError.linkExpired
        default: break
        }
      }
      if error is URLError { throw MockPackerContracts.AuthError.offline }
      throw RepositoryError.unauthenticated
    }
  }
  public func restoreSession() async throws -> SignedInUser? {
    try await perform {
      try await self.session.restoreSession().map { SignedInUser(id: $0.id, email: $0.email) }
    }
  }
  private func login(_ action: @Sendable () async throws -> UUID) async throws -> SignedInUser {
    try await perform(clearSessionOnCancel: true) {
      await self.gateway.invalidate()
      let id = try await action()
      guard let user = try await self.session.restoreSession(), user.id == id else {
        throw RepositoryError.staleScope
      }
      return SignedInUser(id: id, email: user.email)
    }
  }
  public func signIn(email: String, password: String) async throws -> SignedInUser {
    try await login { try await self.session.signIn(email: email, password: password) }
  }
  public func signIn(with provider: IdentityProvider) async throws -> SignedInUser {
    try await login { try await self.present(provider, self.session) }
  }
  public func completeSignIn(from url: URL) async throws -> SignedInUser {
    try await login { try await self.session.finish(url) }
  }
  public func signUp(email: String, password: String, displayName: String) async throws
    -> SignUpResult
  {
    try await perform(clearSessionOnCancel: true) {
      await self.gateway.invalidate()
      guard
        let id = try await self.session.signUp(
          email: email, password: password, displayName: displayName)
      else { return .confirmationEmailSent }
      return .signedIn(.init(id: id, email: email))
    }
  }
  public func sendPasswordReset(to email: String) async throws {
    try await perform { try await self.session.sendPasswordReset(to: email) }
  }
  public func sendMagicLink(to email: String) async throws {
    try await perform { try await self.session.emailLink(email) }
  }
  public func updatePassword(to password: String) async throws {
    try await perform { try await self.session.updatePassword(to: password) }
  }
  public func signOut() async throws {
    guard !signingOut else { throw RepositoryError.conflict }
    signingOut = true
    defer { signingOut = false }
    generation = UUID()
    await gateway.invalidate()
    do { try await session.logout() } catch { throw RepositoryError.unavailable }
  }
}
