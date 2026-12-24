import Foundation
import Supabase

public enum ServiceError: Error, Equatable {
  case invalidConfiguration, staleScope, invalidInput, invalidResponse, missingCapability,
    accessDenied
  case http(Int)
}

public struct Environment: Sendable {
  let project: URL, netlify: URL, key: String
  public init(project: URL, netlify: URL, publishableKey: String) throws {
    for url in [project, netlify] {
      guard url.scheme == "https", url.host?.isEmpty == false, url.user == nil, url.password == nil,
        url.query == nil, url.fragment == nil, ["", "/"].contains(url.path)
      else { throw ServiceError.invalidConfiguration }
    }
    guard
      publishableKey.range(of: #"^sb_publishable_[A-Za-z0-9_-]+$"#, options: .regularExpression)
        != nil
    else { throw ServiceError.invalidConfiguration }
    self.project = project
    self.netlify = netlify
    key = publishableKey
  }
}

protocol SessionProvider: Sendable {
  func credentials() async throws -> (UUID, String)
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

  init(environment: Environment, callback: URL, storage: any AuthLocalStorage) {
    self.environment = environment
    self.callback = callback
    client = SupabaseClient(
      supabaseURL: environment.project, supabaseKey: environment.key,
      options: .init(
        auth: .init(
          storage: storage, redirectToURL: callback, flowType: .pkce, autoRefreshToken: true)))
  }
  func credentials() async throws -> (UUID, String) {
    let session = try await client.auth.session
    return (session.user.id, session.accessToken)
  }
  public func userID() async throws -> UUID { try await credentials().0 }
  public func refresh() async throws -> UUID { try await client.auth.refreshSession().user.id }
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
    guard url.scheme == callback.scheme, url.host == callback.host, url.port == callback.port,
      url.path == callback.path, url.user == nil, url.password == nil, url.fragment == nil,
      let code = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: {
        $0.name == "code"
      })?.value, !code.isEmpty
    else { throw ServiceError.invalidInput }
    return try await client.auth.exchangeCodeForSession(authCode: code).user.id
  }
  public func logout() async throws { try await client.auth.signOut(scope: .local) }
}
