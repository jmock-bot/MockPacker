import Foundation

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

public struct Scope: Sendable, Equatable {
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
  var weatherCache: [URL: (Date, [Forecast])] = [:]
  var listener: Task<Void, Never>?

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
    listener?.cancel()
    listener = nil
    generation = UUID()
    active = nil
    weatherCache.removeAll()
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
    let base = netlify ? environment.netlify : environment.project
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
    let (data, status) = try await transport.send(req)
    try await validate(scope)
    if status == 401 || status == 403 { throw ServiceError.accessDenied }
    if status == 404 && path.contains("/rpc/") { throw ServiceError.missingCapability }
    guard (200..<300).contains(status) else { throw ServiceError.http(status) }
    return data
  }
}

extension URLQueryItem {
  static func eq(_ key: String, _ value: String) -> Self { .init(name: key, value: "eq." + value) }
}
