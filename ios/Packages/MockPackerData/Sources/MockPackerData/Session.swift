import Foundation
import MockPackerContracts
import Supabase

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

public enum ServiceError: Error, Equatable {
  case invalidConfiguration, staleScope, invalidInput, invalidResponse, missingCapability,
    accessDenied
  case http(Int)
  case shipmentSavedBagPending(UUID)
}

public struct Environment: Sendable {
  let project: URL, netlify: URL?, key: String
  public init(project: URL, netlify: URL?, publishableKey: String) throws {
    for url in [project, netlify].compactMap({ $0 }) {
      guard url.scheme == "https", url.host?.isEmpty == false, url.user == nil, url.password == nil,
        url.query == nil, url.fragment == nil, ["", "/"].contains(url.path)
      else { throw ServiceError.invalidConfiguration }
    }
    // Match the staging-only shell policy in ADR 0002. No production fallback.
    guard let host = project.host?.lowercased(),
      host.wholeMatch(of: /[a-z0-9-]+\.supabase\.co/) != nil,
      host != "ffvipaaexshkqqsmhvxf.supabase.co", project.port == nil,
      publishableKey.wholeMatch(of: /sb_publishable_[A-Za-z0-9_-]+/)
        != nil
    else { throw ServiceError.invalidConfiguration }
    if let netlify {
      // No hosted site has been approved. Only the intercepted fixture pair
      // is allowed; register reviewed project/site pairs here, never a wildcard.
      guard host == "mp-test-fixture.supabase.co", netlify.absoluteString == "https://site.invalid"
      else { throw ServiceError.invalidConfiguration }
    }
    self.project = project
    self.netlify = netlify
    key = publishableKey
  }
  /// A throwaway Supabase on the developer's own computer. The host rule keeps
  /// unencrypted traffic away from anything on the internet.
  public init(local project: URL, publishableKey: String) throws {
    guard project.scheme == "http", project.user == nil, project.password == nil,
      project.query == nil, project.fragment == nil, ["", "/"].contains(project.path),
      project.host?.lowercased().wholeMatch(of: /127\.0\.0\.1|localhost|[a-z0-9-]+\.local/) != nil,
      publishableKey.wholeMatch(of: /sb_publishable_[A-Za-z0-9_-]+/) != nil
    else { throw ServiceError.invalidConfiguration }
    self.project = project
    netlify = nil
    key = publishableKey
  }
}

protocol SessionProvider: Sendable {
  func credentials() async throws -> (UUID, String)
  func renew() async throws
}
extension SessionProvider {
  func renew() async throws { throw ServiceError.accessDenied }
}
public final class NativeSession: SessionProvider, Sendable {
  let client: SupabaseClient
  let environment: Environment
  let callback: URL

  #if canImport(Security)
    public convenience init(environment: Environment, callback: URL) {
      self.init(
        environment: environment, callback: callback,
        storage: KeychainLocalStorage(service: "MockPacker." + environment.project.host!))
    }
  #endif

  init(
    environment: Environment, callback: URL, storage: any AuthLocalStorage,
    transport: URLSession = URLSession(configuration: .ephemeral)
  ) {
    self.environment = environment
    self.callback = callback
    client = SupabaseClient(
      supabaseURL: environment.project, supabaseKey: environment.key,
      options: .init(
        auth: .init(
          storage: storage, redirectToURL: callback, flowType: .pkce, autoRefreshToken: true),
        global: .init(session: transport)))
  }
  func credentials() async throws -> (UUID, String) {
    do {
      let session = try await client.auth.session
      return (session.user.id, session.accessToken)
    } catch let error as Supabase.AuthError where error.errorCode == .sessionNotFound {
      // The server ended it, or it was never there. Other failures may pass.
      throw RepositoryError.unauthenticated
    }
  }
  public func userID() async throws -> UUID { try await credentials().0 }
  public func restoreSession() async throws -> (id: UUID, email: String?)? {
    guard client.auth.currentSession != nil else { return nil }
    let user = try await client.auth.session.user
    return (user.id, user.email)
  }
  public func signIn(email: String, password: String) async throws -> UUID {
    try await client.auth.signIn(email: email, password: password).user.id
  }
  /// Only use for an explicit sign-up. Nil means the confirmation email is pending.
  public func signUp(email: String, password: String, displayName: String) async throws -> UUID? {
    let response = try await client.auth.signUp(
      email: email, password: password, data: ["display_name": .string(displayName)],
      redirectTo: callback)
    if case let .session(session) = response { return session.user.id }
    return nil
  }
  private var resetURL: URL { callback.deletingLastPathComponent().appendingPathComponent("reset") }
  public func sendPasswordReset(to email: String) async throws {
    try await client.auth.resetPasswordForEmail(email, redirectTo: resetURL)
  }
  public func updatePassword(to password: String) async throws {
    _ = try await client.auth.update(user: .init(password: password))
  }
  public func refresh() async throws -> UUID { try await client.auth.refreshSession().user.id }
  func renew() async throws { _ = try await refresh() }
  public func apple(idToken: String, nonce: String) async throws -> UUID {
    try await client.auth.signInWithIdToken(
      credentials: .init(provider: .apple, idToken: idToken, nonce: nonce)
    ).user.id
  }
  public func googleURL() throws -> URL {
    try client.auth.getOAuthSignInURL(provider: .google, redirectTo: callback)
  }
  public func emailLink(_ email: String) async throws {
    try await client.auth.signInWithOTP(email: email, redirectTo: callback, shouldCreateUser: false)
  }
  public func finish(_ url: URL) async throws -> UUID {
    guard client.auth.currentSession == nil else { throw ServiceError.staleScope }
    let code = try Self.callbackCode(url, callback: callback, reset: resetURL)
    return try await client.auth.exchangeCodeForSession(authCode: code).user.id
  }
  static func callbackCode(_ url: URL, callback: URL, reset: URL) throws -> String {
    guard url.scheme == callback.scheme, url.host == callback.host, url.port == callback.port,
      [callback.path, reset.path].contains(url.path), url.user == nil, url.password == nil,
      url.fragment == nil,
      let codes = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.filter({
        $0.name == "code"
      }),
      codes.count == 1, let code = codes.first?.value, !code.isEmpty
    else { throw ServiceError.invalidInput }
    return code
  }
  public func logout() async throws {
    // Supabase removes local credentials before contacting the server. A
    // network failure must not restore a locally signed-out account.
    do { try await client.auth.signOut(scope: .local) } catch {
      guard client.auth.currentSession == nil else { throw RepositoryError.unavailable }
    }
    guard client.auth.currentSession == nil else { throw RepositoryError.unavailable }
  }
}
