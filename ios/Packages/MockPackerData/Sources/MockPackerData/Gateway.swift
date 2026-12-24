import Foundation
import MockPackerContracts

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

public struct Scope: Sendable, Hashable {
  public let user: UUID
  public let trip: UUID?
  private let generation = UUID()
  init(user: UUID, trip: UUID?) {
    self.user = user
    self.trip = trip
  }
  func tripID() throws -> String {
    guard let trip else { throw ServiceError.invalidInput }
    return trip.uuidString.lowercased()
  }
}

protocol Transport: Sendable {
  func send(_ request: URLRequest) async throws -> (Data, Int)
}
private final class NoRedirect: NSObject, URLSessionTaskDelegate {
  func urlSession(
    _ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
    completionHandler: @escaping @Sendable (URLRequest?) -> Void
  ) { completionHandler(nil) }
}
struct HTTP: Transport {
  private let session = URLSession(configuration: .ephemeral)
  func send(_ request: URLRequest) async throws -> (Data, Int) {
    let (bytes, response) = try await session.data(for: request, delegate: NoRedirect())
    guard let http = response as? HTTPURLResponse else { throw ServiceError.invalidResponse }
    return (bytes, http.statusCode)
  }
}

public actor Gateway {
  let environment: Environment
  let auth: any SessionProvider
  let transport: any Transport
  private var active: Scope?
  private var generation = UUID()
  var weatherCache: [URL: (Date, [WeatherDay])] = [:]
  var nextSearch: ContinuousClock.Instant?
  var signedCache: [String: (Date, URL)] = [:]
  var listener: Task<Void, Never>?
  var sending = [Scope: Set<String>]()
  private var renewal: (id: UUID, task: Task<Void, Error>)?

  public init(session: NativeSession) {
    environment = session.environment
    auth = session
    transport = HTTP()
  }
  init(environment: Environment, auth: any SessionProvider, transport: any Transport) {
    self.environment = environment
    self.auth = auth
    self.transport = transport
  }
  public func invalidate() {
    renewal?.task.cancel()
    renewal = nil
    listener?.cancel()
    listener = nil
    generation = UUID()
    active = nil
    weatherCache.removeAll()
    signedCache.removeAll()
    sending.removeAll()
    nextSearch = nil
  }
  public func activate(trip: UUID? = nil) async throws -> Scope {
    invalidate()
    let ticket = generation
    let user = try await auth.credentials().0
    try Task.checkCancellation()
    guard generation == ticket else { throw ServiceError.staleScope }
    let scope = Scope(user: user, trip: trip)
    active = scope
    return scope
  }
  @discardableResult
  func validate(_ scope: Scope) async throws -> String {
    try Task.checkCancellation()
    guard active == scope else { throw ServiceError.staleScope }
    let (id, token) = try await auth.credentials()
    try Task.checkCancellation()
    guard active == scope, id == scope.user, !token.isEmpty else { throw ServiceError.staleScope }
    return token
  }
  func request(
    _ scope: Scope, _ path: String, method: String = "GET", query: [URLQueryItem] = [],
    body: Data? = nil, mime: String = "application/json"
  ) async throws -> Data {
    let token = try await validate(scope)
    let netlify = path.hasPrefix("api/")
    guard let base = netlify ? environment.netlify : environment.project else {
      throw ServiceError.missingCapability
    }
    var url = base.appendingPathComponent(path)
    if !query.isEmpty { url.append(queryItems: query) }
    var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
    req.httpMethod = method
    req.httpBody = body
    req.httpShouldHandleCookies = false
    req.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
    if !netlify { req.setValue(environment.key, forHTTPHeaderField: "apikey") }
    if body != nil { req.setValue(mime, forHTTPHeaderField: "Content-Type") }
    if path.hasPrefix("rest/v1/"), method != "GET" {
      req.setValue("return=representation", forHTTPHeaderField: "Prefer")
    }
    var (data, status) = try await transport.send(req)
    let current = try await validate(scope)
    if status == 401 && method == "GET" {
      if current == token {
        if renewal == nil {
          renewal = (
            UUID(),
            Task { [auth] in
              try Task.checkCancellation()
              try await auth.renew()
            }
          )
        }
        guard let flight = renewal else { throw ServiceError.accessDenied }
        defer { if renewal?.id == flight.id { renewal = nil } }
        do { try await flight.task.value } catch {
          try Task.checkCancellation()
          throw ServiceError.accessDenied
        }
      }
      let fresh = try await validate(scope)
      req.setValue("Bearer " + fresh, forHTTPHeaderField: "Authorization")
      (data, status) = try await transport.send(req)
      try await validate(scope)
    }
    if status == 401 {
      invalidate()
      throw RepositoryError.unauthenticated
    }
    if status == 403 {
      signedCache.removeAll()
      throw ServiceError.accessDenied
    }
    if status == 404 && path.contains("/rpc/") { throw ServiceError.missingCapability }
    if status == 400 && path.hasSuffix("/redeem_trip_invite") {
      struct Failure: Decodable { let message: String }
      if let message = try? JSONDecoder().decode(Failure.self, from: data).message {
        if message.hasPrefix("That invitation has expired") { throw InvitationFailure.expired }
        if message.hasPrefix("That invitation was already used") { throw InvitationFailure.used }
        if message.hasPrefix("That invitation code is not valid") {
          throw InvitationFailure.invalid
        }
      }
    }
    guard (200..<300).contains(status) else { throw ServiceError.http(status) }
    return data
  }
}

extension URLQueryItem {
  static func eq(_ key: String, _ value: String) -> Self { .init(name: key, value: "eq." + value) }
}
