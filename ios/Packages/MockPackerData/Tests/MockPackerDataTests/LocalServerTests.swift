import Foundation
import MockPackerContracts
import Supabase
import XCTest

@testable import MockPackerData

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

/// Runs the real client against a local Supabase (`npx supabase start`). Skipped unless
/// MP_LOCAL_SUPABASE_URL and MP_LOCAL_SUPABASE_KEY are set. `Environment(local:)` accepts
/// only this computer, so these tests can't reach a hosted project.
@MainActor final class LocalServerTests: XCTestCase {
  private struct Person {
    let auth: NativeAuth
    let user: SignedInUser
    let services: LiveTripServices
    let email: String
  }
  private let password = "local-only-password"

  private func client() throws -> (NativeAuth, NativeSession) {
    let values = ProcessInfo.processInfo.environment
    guard let url = values["MP_LOCAL_SUPABASE_URL"].flatMap(URL.init(string:)),
      let key = values["MP_LOCAL_SUPABASE_KEY"]
    else { throw XCTSkip("No local Supabase") }
    let session = NativeSession(
      environment: try MockPackerData.Environment(local: url, publishableKey: key),
      callback: URL(string: "mockpacker-dev://auth/callback")!, storage: MemoryStorage())
    return (
      NativeAuth(session: session) { _, _ in throw RepositoryError.missingCapability }, session
    )
  }
  private func signUp(_ name: String) async throws -> Person {
    let (auth, session) = try client()
    let email = "\(UUID().uuidString.lowercased())@example.com"
    guard
      case .signedIn(let user) = try await auth.signUp(
        email: email, password: password, displayName: name)
    else { throw XCTSkip("The local server asks for email confirmation") }
    return Person(
      auth: auth, user: user, services: LiveTripServices(userID: user.id, session: session),
      email: email)
  }
  private func request(
    id: UUID = UUID(), role: TripRole = .traveler, items: [PackingItemDraft] = []
  ) throws -> CreateTripRequest {
    CreateTripRequest(
      requestID: id,
      trip: TripDraft(
        name: "Weekend", tripType: .group, city: "Austin", region: "TX", country: "US",
        startDate: try LocalDate("2027-05-01"), endDate: try LocalDate("2027-05-03"),
        travelersCount: 2, lat: 30.27, lon: -97.74, notes: "Bring sunscreen"),
      members: [MemberDraft(name: "Sam", role: role, color: "#a16207")],
      activities: [
        ActivityDraft(
          name: "Dinner", kind: "formal_dinner", date: try LocalDate("2027-05-02"),
          startTime: "19:30", setting: "indoor", intensity: "low")
      ], packingItems: items)
  }
  private func create(_ request: CreateTripRequest, by person: Person) async throws -> UUID {
    // A new folder each time stands for a reinstalled app that lost its receipt.
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: folder) }
    return try await TripCreation(
      userID: person.user.id, directory: folder, server: person.services
    ).create(request, userID: person.user.id)
  }
  private func trips(of person: Person) async throws -> [Trip] {
    try await person.services.services(for: nil).trips(userID: person.user.id, page: PageRequest())
  }
  private func expect<E: Error & Equatable>(
    _ expected: E, line: UInt = #line, _ work: () async throws -> Void
  ) async {
    do {
      try await work()
      XCTFail("Expected \(expected)", line: line)
    } catch { XCTAssertEqual(error as? E, expected, "\(error)", line: line) }
  }

  func testTripsSurviveSigningOutAndBackIn() async throws {
    let owner = try await signUp("Ana")
    let request = try request()
    let id = try await create(request, by: owner)
    let again = try await create(request, by: owner)
    XCTAssertEqual(id, again)
    let created = try await trips(of: owner)
    XCTAssertEqual(created.map(\.id), [id])
    XCTAssertEqual(created.first?.travelersCount, 2)

    let scope = TripScope(userID: owner.user.id, tripID: id)
    let open = try await owner.services.services(for: id)
    let members = try await open.members(in: scope, page: PageRequest())
    XCTAssertEqual(members.first { $0.userID == owner.user.id }?.role, .owner)
    XCTAssertEqual(members.first { $0.userID == owner.user.id }?.name, "Ana")
    XCTAssertEqual(members.first { $0.name == "Sam" }?.joined, false)
    let activity = try await open.activities(in: scope, page: PageRequest()).first
    XCTAssertEqual(activity?.date?.rawValue, "2027-05-02")
    let feed = try await open.feed(in: scope, page: PageRequest())
    XCTAssertEqual(feed.map(\.actorName), ["Ana"])

    let item = try await open.addPackingItem(
      .init(name: "Jacket", category: "Clothing", notes: "Navy"), in: scope)
    let extra = try await open.addPackingItem(.init(name: "Hat", category: "Clothing"), in: scope)
    try await open.updatePackingItem(id: item, fields: .init(packed: true, notes: .clear), in: scope)
    try await open.removePackingItem(id: extra, in: scope)

    try await owner.auth.signOut()
    let signedOut = try await owner.auth.restoreSession()
    XCTAssertNil(signedOut)
    await expect(RepositoryError.unauthenticated) { _ = try await self.trips(of: owner) }
    await expect(MockPackerContracts.AuthError.wrongEmailOrPassword) {
      _ = try await owner.auth.signIn(email: owner.email, password: "wrong-password")
    }
    let back = try await owner.auth.signIn(email: owner.email, password: password)
    XCTAssertEqual(back, owner.user)
    let items = try await owner.services.services(for: id)
      .packingItems(in: scope, page: PageRequest())
    XCTAssertEqual(items.map(\.name), ["Jacket"])
    XCTAssertEqual(items.first?.packed, true)
    XCTAssertNil(items.first?.notes)
  }

  func testAnInvitedTravelerSharesTheTripAndOthersDoNot() async throws {
    let owner = try await signUp("Ana")
    let sam = try await signUp("Sam")
    let stranger = try await signUp("Lee")
    let id = try await create(request(), by: owner)
    let scope = TripScope(userID: owner.user.id, tripID: id)
    let open = try await owner.services.services(for: id)
    let seat = try await open.members(in: scope, page: PageRequest()).first { $0.name == "Sam" }
    let code = try await open.inviteCode(memberID: XCTUnwrap(seat).id, in: scope)

    let before = try await trips(of: sam)
    XCTAssertEqual(before, [])
    let joined = try await sam.services.services(for: nil).redeem(code, userID: sam.user.id)
    XCTAssertEqual(joined, id)
    let theirs = TripScope(userID: sam.user.id, tripID: id)
    let shared = try await sam.services.services(for: id)
    let item = try await shared.addPackingItem(
      .init(name: "Speaker", category: "Electronics"), in: theirs)
    try await shared.sendMessage("I packed the speaker", in: theirs)
    let seen = try await open.packingItems(in: scope, page: PageRequest())
    XCTAssertEqual(seen.map(\.id), [item])
    let chat = try await open.chat(in: scope, before: nil, limit: 10)
    XCTAssertEqual(chat.messages.map(\.authorName), ["Sam"])
    // A traveler can't invite.
    do {
      _ = try await shared.addMember(
        .init(name: "Lee", role: .traveler, color: "#15803d"), in: theirs)
      XCTFail()
    } catch let error as RepositoryError { XCTAssertEqual(error, .accessDenied) }

    let hidden = try await trips(of: stranger)
    XCTAssertEqual(hidden, [])
    await expect(RepositoryError.revokedMembership) {
      _ = try await stranger.services.services(for: id)
        .trip(in: TripScope(userID: stranger.user.id, tripID: id))
    }
    await expect(InvitationFailure.used) {
      _ = try await stranger.services.services(for: nil).redeem(code, userID: stranger.user.id)
    }
  }

  func testAFailedCreationLeavesNothingBehind() async throws {
    let owner = try await signUp("Ana")
    let other = try await signUp("Lee")
    // The server refuses a second owner after the trip row was written. This goes past
    // TripCreation, which would refuse it first.
    do {
      _ = try await owner.services.create(request(role: .owner), userID: owner.user.id)
      XCTFail()
    } catch {}
    // Items are saved after the trip, and must not be dropped silently.
    do {
      let items = [PackingItemDraft(name: "Hat", category: "Clothing")]
      _ = try await owner.services.create(request(items: items), userID: owner.user.id)
      XCTFail()
    } catch {}
    let none = try await trips(of: owner)
    XCTAssertEqual(none, [])
    // Someone else's request ID reveals and changes nothing.
    let taken = try request()
    _ = try await create(taken, by: other)
    await expect(RepositoryError.conflict) { _ = try await self.create(taken, by: owner) }
    // Two sends of one request at the same moment make one trip.
    let twice = try request()
    async let first = owner.services.create(twice, userID: owner.user.id)
    async let second = owner.services.create(twice, userID: owner.user.id)
    let ids = try await [first, second]
    XCTAssertEqual(ids, [twice.requestID, twice.requestID])
    let one = try await trips(of: owner)
    XCTAssertEqual(one.count, 1)
  }

  func testDifferentTripsLoadAtTheSameTime() async throws {
    let owner = try await signUp("Ana")
    let a = try await create(request(), by: owner)
    let b = try await create(request(), by: owner)
    let services = owner.services
    let user = owner.user.id
    let counts = try await withThrowingTaskGroup(of: Int.self) { group in
      for _ in 1...5 {
        group.addTask {
          try await services.services(for: nil).trips(userID: user, page: PageRequest()).count
        }
        for trip in [a, b] {
          group.addTask {
            try await services.services(for: trip)
              .members(in: TripScope(userID: user, tripID: trip), page: PageRequest()).count
          }
        }
      }
      var counts: [Int] = []
      for try await count in group { counts.append(count) }
      return counts
    }
    XCTAssertEqual(counts, Array(repeating: 2, count: 15))
  }

  func testEmailedLinksComeBackToTheApp() async throws {
    let owner = try await signUp("Ana")
    try await owner.auth.signOut()
    try await owner.auth.sendMagicLink(to: owner.email)
    let link = try await emailedLink(to: owner.email, path: "/callback")
    let user = try await owner.auth.completeSignIn(from: link)
    XCTAssertEqual(user, owner.user)
    try await owner.auth.signOut()

    // The server sends each person at most one email a second.
    try await Task.sleep(for: .milliseconds(1100))
    try await owner.auth.sendPasswordReset(to: owner.email)
    let reset = try await emailedLink(to: owner.email, path: "/reset")
    _ = try await owner.auth.completeSignIn(from: reset)
    try await owner.auth.updatePassword(to: "another-local-password")
    try await owner.auth.signOut()
    let back = try await owner.auth.signIn(email: owner.email, password: "another-local-password")
    XCTAssertEqual(back, owner.user)
  }

  /// Opens the newest email in the local mail catcher and follows its link up to the app's scheme.
  private func emailedLink(to email: String, path: String) async throws -> URL {
    struct Inbox: Decodable {
      struct Message: Decodable { let ID: String }
      let messages: [Message]
    }
    struct Body: Decodable { let Text: String }
    let mail = URL(string: "http://127.0.0.1:54324/api/v1/")!
    for _ in 1...20 {
      let search = mail.appending(path: "search")
        .appending(queryItems: [.init(name: "query", value: "to:\(email)")])
      let inbox = try JSONDecoder().decode(
        Inbox.self, from: try await URLSession.shared.data(from: search).0)
      for message in inbox.messages {
        let (data, _) = try await URLSession.shared.data(
          from: mail.appending(path: "message/\(message.ID)"))
        let text = try JSONDecoder().decode(Body.self, from: data).Text
        guard let match = text.firstMatch(of: /http:\/\/[^\s)]+\/auth\/v1\/verify\?[^\s)]+/),
          let url = URL(string: String(match.output)), url.absoluteString.contains(path)
        else { continue }
        do {
          _ = try await URLSession(configuration: .ephemeral).data(from: url)
        } catch let error as URLError {
          // The server redirects to the app, which URLSession can't open but does name.
          return try XCTUnwrap(error.failingURL)
        }
      }
      try await Task.sleep(for: .milliseconds(250))
    }
    throw URLError(.timedOut)
  }
}
