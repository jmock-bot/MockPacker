import MockPackerContracts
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
  var refreshes = 0
  func renew() async throws {
    refreshes += 1
    try await Task.sleep(for: .milliseconds(15))
  }
  init(_ replies: [(String, Int)]) { self.replies = replies }
  func switchOnSend() { switchAfterSend = true }
  func credentials() -> (UUID, String) { (user, refreshes == 0 ? "fixture" : "fresh") }
  private var hold = false
  private var waiting: CheckedContinuation<Void, Never>?
  func pause() { hold = true }
  func release() {
    hold = false
    waiting?.resume()
    waiting = nil
  }
  func send(_ request: URLRequest) async throws -> (Data, Int) {
    requests.append(request)
    if hold { await withCheckedContinuation { waiting = $0 } }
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
  private func row(_ name: String, tripID: UUID, id: UUID) throws -> String {
    let path = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .appendingPathComponent(
        "../../../MockPackerContracts/Tests/MockPackerContractsTests/Fixtures/rows.json"
      ).standardizedFileURL
    let fixtures =
      try JSONSerialization.jsonObject(with: Data(contentsOf: path)) as! [String: [String: Any]]
    var value = try XCTUnwrap(fixtures[name])
    value["id"] = id.uuidString
    if value["trip_id"] != nil { value["trip_id"] = tripID.uuidString }
    return String(decoding: try JSONSerialization.data(withJSONObject: value), as: UTF8.self)
  }
  func testTypedTripListSelectionPatchAndSwitch() async throws {
    let other = UUID()
    let first = try row("Trip", tripID: trip, id: trip)
    let second = try row("Trip", tripID: other, id: other)
    let item = try row("PackingItem", tripID: trip, id: id)
    let f = Fake([
      ("[\(first),\(second)]", 200), ("[\(first)]", 200), ("[\(item)]", 200),
      ("[{\"id\":\"\(id)\"}]", 200), ("[\(item)]", 200),
    ])
    let session = try SDKTests.fixtureSession()
    let auth = NativeAuth(session: session) { _, _ in throw CancellationError() }
    let signedIn = try await auth.signIn(email: "a@example.invalid", password: "fixture")
    let api = Gateway(environment: session.environment, auth: session, transport: f)
    let s = try await api.activate()
    XCTAssertEqual(s.user, signedIn.id)
    let list = try await api.activate()
    let trips = try await NativeRepositories(gateway: api, scope: list).trips(
      userID: s.user, page: PageRequest())
    XCTAssertEqual(trips.map(\.id), [trip, other])
    let a = TripScope(userID: s.user, tripID: trip)
    let repo = try await NativeRepositories(gateway: api, scope: api.activate(trip: trip))
    let detail = try await repo.trip(in: a)
    XCTAssertEqual(detail.startDate, trips[0].startDate)
    let items = try await repo.packingItems(in: a, page: PageRequest())
    XCTAssertTrue(items[0].facts.packed)
    try await repo.updatePackingItem(id: id, fields: .init(packed: false, notes: .clear), in: a)
    let requests = await f.requests
    XCTAssertTrue(requests[0].url!.absoluteString.contains("start_date.asc,id.asc"))
    XCTAssertTrue(requests[2].url!.absoluteString.contains("category.asc,name.asc,id.asc"))
    let patch = try JSONSerialization.jsonObject(with: requests[3].httpBody!) as! [String: Any]
    XCTAssertEqual(Set(patch.keys), ["packed", "notes"])
    XCTAssertTrue(patch["notes"] is NSNull)
    XCTAssertEqual(patch["packed"] as? Bool, false)
    let b = try await NativeRepositories(gateway: api, scope: api.activate(trip: other))
    do {
      _ = try await repo.trip(in: a)
      XCTFail()
    } catch RepositoryError.staleScope {}
    do {
      _ = try await b.packingItems(in: .init(userID: s.user, tripID: other), page: PageRequest())
      XCTFail()
    } catch RepositoryError.invalidResponse {}
  }
  func testChatTiesAndExpiredInvitation() async throws {
    let first = try row("ChatMessage", tripID: trip, id: id)
    let second = try row("ChatMessage", tripID: trip, id: UUID())
    let (api, s, f) = try await setup([
      ("[\(first),\(second)]", 200), ("[\(second)]", 200),
      (#"{"message":"That invitation has expired"}"#, 400),
    ])
    let repo = NativeRepositories(gateway: api, scope: s)
    let key = TripScope(userID: s.user, tripID: trip)
    let page = try await repo.chat(in: key, before: nil, limit: 1)
    XCTAssertEqual(page.nextCursor?.id, id)
    let last = try await repo.chat(in: key, before: page.nextCursor, limit: 1)
    XCTAssertNil(last.nextCursor)
    XCTAssertNotEqual(page.messages.first?.id, last.messages.first?.id)
    let merged = try NativeRepositories.appendHistory(
      last, to: page.messages + last.messages, in: key)
    XCTAssertEqual(merged, page.messages + last.messages)
    let url = await f.requests[1].url!.absoluteString
    XCTAssertTrue(url.contains(".123456Z,id.lt."))
    do {
      _ = try await repo.redeem(InviteCode("fixture"), userID: s.user)
      XCTFail()
    } catch InvitationFailure.expired {}
  }
  func testConcurrentUnauthorizedReadsRefreshOnceAndDoNotReplayWrites() async throws {
    let (api, s, f) = try await setup([("", 401), ("", 401), ("[]", 200), ("[]", 200), ("", 401)])
    async let a = api.rows(.packing, in: s, as: String.self)
    async let b = api.rows(.members, in: s, as: String.self)
    _ = try await (a, b)
    do {
      try await api.update(.packing, id: id, fields: ["packed": true], in: s)
      XCTFail()
    } catch RepositoryError.unauthenticated {}
    try await error(.staleScope) { _ = try await api.validate(s) }
    let calls = await f.refreshes
    XCTAssertEqual(calls, 1)
    let requests = await f.requests
    XCTAssertEqual(requests.filter { $0.httpMethod == "PATCH" }.count, 1)
    XCTAssertEqual(requests.last?.value(forHTTPHeaderField: "Authorization"), "Bearer fresh")
  }
  func testDuplicateSendDoesNotQueueSecondPOST() async throws {
    let (api, s, f) = try await setup([("[{\"id\":\"\(id)\"}]", 201)])
    let repo = NativeRepositories(gateway: api, scope: s)
    let key = TripScope(userID: s.user, tripID: trip)
    await f.pause()
    let first = Task { try await repo.sendMessage("test", in: key) }
    while await f.requests.isEmpty { await Task.yield() }
    do {
      try await repo.sendMessage(" test ", in: key)
      XCTFail()
    } catch RepositoryError.conflict {}
    await f.release()
    try await first.value
    let count = await f.requests.count
    XCTAssertEqual(count, 1)
  }
  func testInviteRotationUsedAndViewerDenial() async throws {
    let (api, s, f) = try await setup([
      ("\"old\"", 200), ("\"new\"", 200),
      (#"{"message":"That invitation was already used by someone else."}"#, 400), ("", 403),
    ])
    let repo = NativeRepositories(gateway: api, scope: s)
    let key = TripScope(userID: s.user, tripID: trip)
    let original = try await repo.inviteCode(memberID: id, in: key)
    let renewed = try await repo.inviteCode(memberID: id, in: key)
    XCTAssertNotEqual(original, renewed)
    XCTAssertEqual(String(describing: renewed), "<redacted invitation>")
    do {
      _ = try await repo.redeem(original, userID: s.user)
      XCTFail()
    } catch InvitationFailure.used {}
    do {
      try await repo.changeRole(memberID: id, to: .owner, in: key)
      XCTFail()
    } catch RepositoryError.invalidInput {}
    do {
      try await repo.sendMessage("no", in: key)
      XCTFail()
    } catch RepositoryError.accessDenied {}
    let count = await f.requests.count
    XCTAssertEqual(count, 4)
  }
  func testMediaPermissionLossAndDelete() async throws {
    let member = (#"[{"role":"organizer"}]"#, 200)
    let (api, s, f) = try await setup([member, ("", 204), ("", 403)])
    let path = trip.uuidString + "/test.jpg"
    try await api.deletePhoto(path: path, in: s)
    let requests = await f.requests
    XCTAssertEqual(requests.last?.httpMethod, "DELETE")
    try await error(.accessDenied) { _ = try await api.privateURL(path: path, in: s) }
    try await error(.staleScope) { _ = try await api.validate(s) }
  }
  func testSanitizedUploadFailureDoesNotReturnAPath() async throws {
    let (api, s, f) = try await setup([("", 503)])
    try await error(.http(503)) {
      _ = try await api.storeJPEG(Data([0xff, 0xd8, 0xff, 0xd9]), in: s)
    }
    let req = await f.requests.first
    XCTAssertEqual(req?.value(forHTTPHeaderField: "Content-Type"), "image/jpeg")
    XCTAssertTrue(
      req?.url?.path.contains("/trip-photos/" + trip.uuidString.lowercased() + "/") == true)
  }
  func testStatusOnlyShipmentUsesCommittedLink() async throws {
    let item = UUID()
    let ack = #"[{"id":"\#(id)","packing_item_id":"\#(item)"}]"#
    let (api, s, f) = try await setup([(ack, 200), ("", 403)])
    let repo = NativeRepositories(gateway: api, scope: s)
    try await error(.shipmentSavedBagPending(id)) {
      try await repo.account(s.user) { @Sendable [id] in
        try await api.update(.shipments, id: id, fields: ["status": "delivered"], in: s)
      }
    }
    let requests = await f.requests
    XCTAssertEqual(requests.count, 2)
    XCTAssertTrue(requests.last?.url?.absoluteString.contains(item.uuidString) == true)
  }
  func testShipmentMapsLinkedItemAndPartialFailure() async throws {
    let item = UUID()
    let ack = "[{\"id\":\"\(id)\"}]"
    let (api, s, f) = try await setup([
      (ack, 200), ("[{\"id\":\"\(item)\"}]", 200), (ack, 201), ("", 403),
    ])
    let fields = ["packing_item_id": item.uuidString, "status": "out_for_delivery"]
    try await api.update(.shipments, id: id, fields: fields, in: s)
    try await error(.shipmentSavedBagPending(id)) {
      _ = try await api.insert(.shipments, fields: fields, in: s)
    }
    let requests = await f.requests
    XCTAssertEqual(
      requests.map { $0.url!.lastPathComponent },
      ["shipments", "packing_items", "shipments", "packing_items"])
    XCTAssertEqual(
      try JSONDecoder().decode([String: String].self, from: requests[1].httpBody!),
      ["status": "shipped"])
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
  func testMissingEndpointNeverContactsAProvider() async throws {
    let fake = Fake([])
    let env = try Environment(
      project: URL(string: "https://mp-test-fixture.supabase.co")!, netlify: nil,
      publishableKey: "sb_publishable_fixture")
    let api = Gateway(environment: env, auth: fake, transport: fake)
    let scope = try await api.activate(trip: trip)
    let key = TripScope(userID: scope.user, tripID: trip)
    let repo = NativeRepositories(gateway: api, scope: scope)
    let result = try await repo.search("hat", in: key)
    XCTAssertEqual(result, .unavailable)
    let tracking = try await repo.tracking(carrier: "ups", number: "fixture", in: key)
    XCTAssertEqual(tracking, .manual)
    let days = try await api.weather(
      lat: 1, lon: 2, start: "2027-01-01", end: "2027-01-02", in: scope,
      now: Date(timeIntervalSince1970: 1_798_761_600))
    XCTAssertEqual(days.count, 2)
    XCTAssertTrue(days.allSatisfy { $0.code == nil })
    let requests = await fake.requests
    XCTAssertTrue(requests.isEmpty)
  }
  func testCacheAndMissingWeather() async throws {
    let (api, s, f) = try await setup([
      (#"{"ok":true,"data":{"daily":{"time":["2027-01-01"],"temperature_2m_min":[null]}}}"#, 200)
    ])
    for _ in 0..<2 {
      let days = try await api.weather(
        lat: 1, lon: 2, start: "2027-01-01", end: "2027-01-01", in: s,
        now: Date(timeIntervalSince1970: 1_798_761_600))
      XCTAssertEqual(days.count, 1)
      XCTAssertNil(days.first?.tMin)
      XCTAssertNil(days.first?.precipProb)
    }
    let count = await f.requests.count
    XCTAssertEqual(count, 1)
  }
  func testForecastClampsPadsAndPreservesZero() async throws {
    let (api, s, f) = try await setup([
      (#"{"ok":true,"data":{"daily":{"time":["2027-03-14"],"temperature_2m_min":[0]}}}"#, 200)
    ])
    let now = ISO8601DateFormatter().date(from: "2027-03-01T06:00:00Z")!
    let remote = try await api.weather(
      lat: 1, lon: 2, start: "2099-01-01", end: "2099-01-03", in: s, now: now)
    XCTAssertEqual(remote.count, 3)
    XCTAssertTrue(remote.allSatisfy { $0.facts.tMin == nil })
    let days = try await api.weather(
      lat: 1, lon: 2, start: "2027-03-13", end: "2027-03-18", in: s, now: now)
    XCTAssertEqual(days.count, 6)
    XCTAssertEqual(days[1].facts.tMin, 0)
    XCTAssertNil(days.last?.facts.tMin)
    let requests = await f.requests
    XCTAssertEqual(requests.count, 1)
    XCTAssertTrue(requests[0].url!.absoluteString.contains("end=2027-03-16"))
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
  func testSignedCacheRenewsAndRevocationLocksScope() async throws {
    let path = trip.uuidString + "/a.jpg"
    let member = (#"[{"role":"traveler"}]"#, 200)
    let signed = ("{\"signedURL\":\"/object/sign/trip-photos/\(path)?token=fixture\"}", 200)
    let (api, s, f) = try await setup([member, signed, member, member, signed, ("[]", 200)])
    let now = Date()
    for delta in [0.0, 1.0, 841.0] {
      _ = try await api.privateURL(path: path, in: s, now: now.addingTimeInterval(delta))
    }
    let signs = await f.requests.filter { $0.httpMethod == "POST" }.count
    XCTAssertEqual(signs, 2)
    try await error(.accessDenied) { _ = try await api.privateURL(path: path, in: s) }
    try await error(.staleScope) { _ = try await api.privateURL(path: path, in: s) }
    let empty = await api.signedCache.isEmpty
    XCTAssertTrue(empty)
  }
  func testProviderErrorsAndMalformedDates() async throws {
    let (api, s, f) = try await setup([
      ("", 403), ("", 429), ("", 503),
      (#"{"ok":true,"data":{"daily":{"time":["2027-01-01","2027-01-01"]}}}"#, 200),
    ])
    for expected in [ServiceError.accessDenied, .http(429), .http(503), .invalidResponse] {
      try await error(expected) {
        _ = try await api.weather(
          lat: 0, lon: 0, start: "2027-01-01", end: "2027-01-01", in: s,
          now: Date(timeIntervalSince1970: 1_798_761_600))
      }
    }
    let count = await f.requests.count
    XCTAssertEqual(count, 4)
  }
  func testDeleteMissedEventAndAuthoritativeReconciliation() async throws {
    let row = try row("PackingItem", tripID: trip, id: id)
    let (api, s, f) = try await setup([("[\(row)]", 200), ("[]", 200), ("[]", 200)])
    let repo = NativeRepositories(gateway: api, scope: s)
    let scope = TripScope(userID: s.user, tripID: trip)
    let batch = ChangeBatch()
    let clock = ContinuousClock()
    let start = clock.now
    for _ in 0..<120 { await batch.record(.packing) }
    await batch.recordDelete(.packing)
    var visible = [PackingItem]()
    for table in await batch.drain() where table == .packing {
      visible = try await repo.packingItems(in: scope, page: PageRequest())
    }
    XCTAssertEqual(visible.count, 1)
    await batch.reconnect()
    for table in await batch.drain() where table == .packing {
      visible = try await repo.packingItems(in: scope, page: PageRequest())
    }
    XCTAssertTrue(visible.isEmpty)
    let count = await f.requests.count
    XCTAssertEqual(count, 2)
    print(
      "fixture: 120 changes + delete + reconnect, \(count) packing reads in \(start.duration(to:clock.now))"
    )
    try await error(.accessDenied) { _ = try await api.verifyMembership(in: s) }
    do {
      _ = try await repo.packingItems(in: scope, page: PageRequest())
      XCTFail()
    } catch RepositoryError.staleScope {}
  }
  func testSlowConsumerCannotDrainOldScopeAfterSwitch() async throws {
    let (api, s, _) = try await setup([])
    let repo = NativeRepositories(gateway: api, scope: s)
    let key = TripScope(userID: s.user, tripID: trip)
    let (stream, producer) = AsyncThrowingStream<Set<Resource>, Error>.makeStream(
      bufferingPolicy: .bufferingNewest(1))
    var reader = repo.invalidations(in: key, source: stream).makeAsyncIterator()
    producer.yield(Resource.published)
    let first = try await reader.next()
    XCTAssertNotNil(first)
    for _ in 0..<120 { producer.yield(Resource.published) }
    _ = try await api.activate(trip: UUID())
    do {
      _ = try await reader.next()
      XCTFail()
    } catch RepositoryError.staleScope {}
    producer.finish()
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
  func testPackingStreamReplacesDeletedRowsAndStopsAtRevocation() async throws {
    let data = try row("PackingItem", tripID: trip, id: id)
    let (api, s, f) = try await setup([("[\(data)]", 200), ("[]", 200)])
    let repo = NativeRepositories(gateway: api, scope: s)
    let scope = TripScope(userID: s.user, tripID: trip)
    let (events, sink) = AsyncThrowingStream<RealtimeInvalidation, Error>.makeStream()
    var iterator = repo.packingUpdates(in: scope, changes: events).makeAsyncIterator()
    for expected in [1, 0] {
      sink.yield(
        .init(
          scope: scope, resource: .packing, change: expected == 1 ? .reconcile : .delete, rowID: id)
      )
      guard case .refreshing = try await iterator.next(),
        case let .snapshot(rows) = try await iterator.next()
      else { return XCTFail() }
      XCTAssertEqual(rows.count, expected)
    }
    sink.finish(throwing: RepositoryError.revokedMembership)
    do {
      _ = try await iterator.next()
      XCTFail()
    } catch RepositoryError.revokedMembership {}
    let count = await f.requests.count
    XCTAssertEqual(count, 2)
  }
}
