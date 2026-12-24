import XCTest

@testable import MockPackerData

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

private actor Fake: Transport, SessionProvider {
  var user = UUID()
  var requests: [URLRequest] = []
  var replies: [(String, Int)]
  var switchAfterSend = false
  init(_ replies: [(String, Int)]) { self.replies = replies }
  func switchOnSend() { switchAfterSend = true }
  func credentials() -> (UUID, String) { (user, "fixture") }
  func send(_ request: URLRequest) throws -> (Data, Int) {
    requests.append(request)
    if switchAfterSend { user = UUID() }
    guard !replies.isEmpty else { throw ServiceError.invalidResponse }
    let (text, status) = replies.removeFirst()
    return (Data(text.utf8), status)
  }
}

@MainActor final class GatewayTests: XCTestCase {
  private let trip = UUID(), id = UUID()
  private func setup(_ replies: [(String, Int)]) async throws -> (Gateway, Scope, Fake) {
    let fake = Fake(replies)
    let env = try Environment(
      project: URL(string: "https://mp-test-fixture.supabase.co")!,
      netlify: URL(string: "https://site.invalid")!, publishableKey: "sb_publishable_test")
    let api = Gateway(environment: env, auth: fake, transport: fake)
    return (api, try await api.activate(trip: trip), fake)
  }
  private func error(_ expected: ServiceError, _ block: () async throws -> Void) async throws {
    do {
      try await block()
      XCTFail("expected failure")
    } catch let e as ServiceError { XCTAssertEqual(e, expected) }
  }
  func testChatTieAndAuthor() async throws {
    let (api, s, f) = try await setup([("[]", 200), ("[{\"id\":\"\(id)\"}]", 201)])
    let cursor = try ChatCursor(createdAt: "2027-01-03T00:00:00.123456+00:00", id: id)
    _ = try await api.chat(in: s, before: cursor, as: String.self)
    try await api.sendMessage("hi", in: s)
    let requests = await f.requests
    let url = try XCTUnwrap(requests[0].url?.absoluteString.removingPercentEncoding)
    XCTAssertTrue(url.contains("order=created_at.desc,id.desc"))
    XCTAssertTrue(url.contains("created_at.eq.2027-01-03T00:00:00.123456Z,id.lt.\(id)"))
    XCTAssertTrue(url.contains("trip_id=eq." + trip.uuidString.lowercased()))
    let body = try JSONDecoder().decode(
      [String: String].self, from: XCTUnwrap(requests[1].httpBody))
    XCTAssertEqual(
      body,
      [
        "body": "hi", "kind": "message", "author_id": s.user.uuidString,
        "trip_id": trip.uuidString.lowercased(),
      ])
    XCTAssertThrowsError(try ChatCursor(createdAt: "bad", id: id))
  }
  func testRPCs() async throws {
    let (api, s, f) = try await setup([
      ("\"\(trip)\"", 200), ("\"invite\"", 200), ("", 204), ("\"\(id)\"", 200), ("", 404),
    ])
    let redeemed = try await api.redeem("invite", in: s)
    let code = try await api.inviteCode(member: id, in: s)
    try await api.importChat([.init(sender: "Ed", body: "hi")], in: s)
    let demo = try await api.seedDemo(in: s)
    XCTAssertEqual(demo, id)
    XCTAssertEqual(redeemed, trip)
    XCTAssertEqual(code, "invite")
    let requests = await f.requests
    XCTAssertEqual(
      requests.map { $0.url!.lastPathComponent },
      ["redeem_trip_invite", "trip_invite_code", "import_trip_chat", "seed_demo_trip"])
    let body =
      try JSONSerialization.jsonObject(with: XCTUnwrap(requests[2].httpBody)) as? NSDictionary
    XCTAssertEqual(body?["p_lines"] as? [[String: String]], [["author_name": "Ed", "body": "hi"]])
    try await error(.missingCapability) { _ = try await api.redeem("invite", in: s) }
  }
  func testStaleInFlight() async throws {
    let (api, s, f) = try await setup([("[]", 200)])
    await f.switchOnSend()
    try await error(.staleScope) { _ = try await api.rows(.members, in: s, as: String.self) }
  }
  func testGenerationAndCancellation() async throws {
    let (api, s, f) = try await setup([])
    let next = try await api.activate(trip: trip)
    try await error(.staleScope) { _ = try await api.rows(.packing, in: s, as: String.self) }
    let job = Task {
      withUnsafeCurrentTask { $0?.cancel() }
      return try await api.rows(.packing, in: next, as: String.self)
    }
    do {
      _ = try await job.value
      XCTFail()
    } catch is CancellationError {}
    let count = await f.requests.count
    XCTAssertEqual(count, 0)
  }
  func testNoSilentSuccess() async throws {
    let (api, s, _) = try await setup([("[]", 200), ("denied", 403), ("", 503), ("[]", 200)])
    try await error(.accessDenied) {
      try await api.update(.packing, id: id, fields: ["packed": true], in: s)
    }
    try await error(.accessDenied) { _ = try await api.rows(.members, in: s, as: String.self) }
    try await error(.http(503)) { _ = try await api.rows(.outfits, in: s, as: String.self) }
    try await error(.accessDenied) { _ = try await api.verifyMembership(in: s) }
    try await error(.staleScope) { _ = try await api.rows(.outfits, in: s, as: String.self) }
  }
  func testWriteScope() async throws {
    let (api, s, f) = try await setup(Array(repeating: ("[{\"id\":\"\(id)\"}]", 200), count: 3))
    try await error(.invalidInput) {
      _ = try await api.insert(.comments, fields: ["author_id": "other"], in: s)
    }
    _ = try await api.insert(.packing, fields: ["name": "hat"], in: s)
    try await api.update(.packing, id: id, fields: ["packed": true], in: s)
    try await api.remove(.packing, id: id, in: s)
    let requests = await f.requests
    XCTAssertEqual(requests.map(\.httpMethod), ["POST", "PATCH", "DELETE"])
    for req in requests.suffix(2) {
      XCTAssertTrue(req.url!.absoluteString.contains("trip_id=eq." + trip.uuidString.lowercased()))
      XCTAssertTrue(req.url!.absoluteString.contains("id=eq.\(id)"))
    }
  }
  func testTripRecovery() async throws {
    let (api, _, _) = try await setup([("", 504), ("[{\"id\":\"\(trip)\"}]", 200)])
    let scope = try await api.activate()
    try await error(.http(504)) {
      _ = try await api.createTrip(id: trip, fields: ["name": "Example"], in: scope)
    }
    let found = try await api.ownsTrip(trip, in: scope)
    XCTAssertTrue(found)
  }
  func testOptionalProviders() async throws {
    let (api, s, f) = try await setup([
      (#"{"ok":true,"configured":false,"results":[]}"#, 200),
      (#"{"ok":true,"configured":true}"#, 200), ("", 429),
    ])
    guard case .unavailable = try await api.search("hat", in: s, as: String.self) else {
      return XCTFail()
    }
    let tracking = try await api.tracking(carrier: "ups", number: "test", in: s)
    XCTAssertEqual(tracking, .configuredButNotLive)
    try await error(.http(429)) { _ = try await api.search("hat", in: s, as: String.self) }
    for req in await f.requests {
      XCTAssertEqual(req.url?.host, "site.invalid")
      XCTAssertNil(req.value(forHTTPHeaderField: "apikey"))
      XCTAssertEqual(req.value(forHTTPHeaderField: "Authorization"), "Bearer fixture")
    }
  }
  func testCacheAndMissingWeather() async throws {
    let (api, s, f) = try await setup([
      (#"{"ok":true,"data":{"daily":{"time":["2027-01-01"],"temperature_2m_min":[null]}}}"#, 200)
    ])
    for _ in 0..<2 {
      let days = try await api.weather(
        lat: 1, lon: 2, start: "2027-01-01", end: "2027-01-01", in: s)
      XCTAssertEqual(days.count, 1)
      XCTAssertNil(days.first?.tMin)
      XCTAssertNil(days.first?.precipProb)
    }
    let count = await f.requests.count
    XCTAssertEqual(count, 1)
  }
  func testPrivatePhotos() async throws {
    let path = trip.uuidString + "/a.jpg"
    let (api, s, _) = try await setup([
      ("{\"signedURL\":\"/object/sign/trip-photos/\(path)?token=fixture\"}", 200),
      ("{\"signedURL\":\"https://other.invalid\"}", 200),
    ])
    let signed = try await api.signedPhoto(path: path, in: s)
    XCTAssertEqual(signed.host, "mp-test-fixture.supabase.co")
    XCTAssertEqual(signed.path, "/storage/v1/object/sign/trip-photos/" + path)
    try await error(.invalidInput) {
      _ = try await api.signedPhoto(path: "\(trip)/../b.jpg", in: s)
    }
    try await error(.invalidResponse) { _ = try await api.signedPhoto(path: path, in: s) }
    try PhotoPolicy.check(15_728_640, "image/jpeg")
    XCTAssertThrowsError(try PhotoPolicy.check(15_728_641, "image/jpeg"))
    XCTAssertThrowsError(try PhotoPolicy.check(10, "text/plain"))
  }
  func testBurstAndReconnect() async {
    let batch = ChangeBatch()
    for _ in 0..<100 { await batch.record(.packing) }
    await batch.record(.comments)
    let first = await batch.drain()
    let second = await batch.drain()
    XCTAssertEqual(first, [.packing, .comments])
    XCTAssertTrue(second.isEmpty)
    await batch.reconnect()
    let full = await batch.drain()
    XCTAssertEqual(full.count, 12)
  }
}
