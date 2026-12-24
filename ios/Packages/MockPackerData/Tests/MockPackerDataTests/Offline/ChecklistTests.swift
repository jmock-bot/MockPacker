import CSQLite
import Foundation
import MockPackerContracts
import XCTest

@testable import MockPackerData

#if os(Linux)
  import Glibc
#endif

private let key = ChecklistKey(
  user: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
  trip: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!)
private let item = UUID(uuidString: "33333333-3333-3333-3333-333333333333")!
private let now = Date(timeIntervalSince1970: 1000)
private func snapshot(
  _ scope: ChecklistKey = key, revision: Int64 = 1, packed: Bool = false,
  role: TripRole = .traveler,
  removed: Bool = false
) -> ChecklistSnapshot {
  let row = ChecklistItem(
    id: item, name: "Hat", category: "Clothing", quantity: 1, packed: packed, revision: revision)
  return .init(key: scope, items: removed ? [] : [row], role: role, refreshedAt: now)
}

private actor Server: ChecklistRemote {
  enum Mode { case online, offline, timeout, lostReply, revoked, forbidden, conflict, paused }
  var mode: Mode = .online
  var current = snapshot()
  var requests = [PackingRequest]()
  var ledger = [UUID: (PackingRequest, ChecklistItem)]()
  var gate: CheckedContinuation<Void, Never>?
  var started: CheckedContinuation<Void, Never>?
  func pauseUntilStarted() async {
    if gate == nil { await withCheckedContinuation { started = $0 } }
  }
  func resume() {
    gate?.resume()
    gate = nil
  }
  func use(_ mode: Mode) { self.mode = mode }
  func replace(_ value: ChecklistSnapshot) { current = value }
  func fetch(_ scope: ChecklistKey) throws -> ChecklistSnapshot {
    if mode == .offline { throw OfflineError.unavailable }
    if mode == .revoked { throw OfflineError.revoked }
    return current
  }
  func apply(_ request: PackingRequest) async throws -> ApplyResult {
    guard current.key == request.key else { throw OfflineError.wrongScope }
    requests.append(request)
    if mode == .paused {
      await withCheckedContinuation {
        gate = $0
        started?.resume()
        started = nil
      }
    }
    if mode == .timeout { throw OfflineError.unavailable }
    if mode == .forbidden { return .forbidden }
    if mode == .conflict { return .conflict }
    if mode == .revoked { throw OfflineError.revoked }
    if let (prior, result) = ledger[request.id] {
      guard prior == request else { throw OfflineError.invalidReply }
      return .accepted(result)
    }
    guard let row = current.items.first, row.revision == request.expectedRevision else {
      return .conflict
    }
    current = snapshot(current.key, revision: row.revision + 1, packed: request.value)
    ledger[request.id] = (request, current.items[0])
    if mode == .lostReply { throw OfflineError.unavailable }
    return .accepted(current.items[0])
  }
}

@MainActor final class ChecklistTests: XCTestCase {
  private let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
    UUID().uuidString)
  private let server = Server()

  func testLockThenLogoutPurgesAllTripsForOnlyThatAccount() async throws {
    let s = try await seeded()
    let otherTrip = ChecklistKey(user: key.user, trip: UUID())
    let otherUser = ChecklistKey(user: UUID(), trip: key.trip)
    for scope in [otherUser, otherTrip] {
      try await s.open(scope)
      await server.replace(snapshot(scope))
      try await s.synchronize(scope, with: server)
      try await s.setPacked(true, item: item, in: scope)
    }
    await s.lock()
    await s.lock()
    try await expect(.wrongScope) { _ = try await s.state(otherTrip) }
    try await s.logout()
    try await s.logout()
    for scope in [key, otherTrip] {
      let reopened = try await store(scope)
      let state = try await reopened.state(scope)
      XCTAssertNil(state)
    }
    let other = try await store(otherUser)
    let retained = try await other.state(otherUser)
    XCTAssertEqual(retained?.pending[item], true)
  }

  func testLogoutCanRetryFailedPurgeWhileLocked() async throws {
    let s = try await seeded()
    try sql(
      "CREATE TRIGGER fail_delete BEFORE DELETE ON checklist BEGIN SELECT RAISE(ABORT,'test'); END;"
    )
    await s.lock()
    try await expect(.storage) { try await s.logout() }
    try await expect(.wrongScope) { _ = try await s.state(key) }
    try sql("DROP TRIGGER fail_delete")
    try await s.logout()
    let reopened = try await store()
    let state = try await reopened.state(key)
    XCTAssertNil(state)
  }

  func testOlderSnapshotCannotRollBackConfirmedEdit() async throws {
    let s = try await seeded()
    let confirmed = try await s.synchronize(key, with: server)
    XCTAssertEqual(confirmed.snapshot.items.first?.revision, 2)
    await server.replace(snapshot(revision: 1, packed: false))
    let next = try await s.synchronize(key, with: server)
    XCTAssertEqual(next.snapshot.items.first?.revision, 2)
    XCTAssertEqual(next.snapshot.items.first?.packed, true)
    let reopened = try await store()
    let durable = try await reopened.state(key)
    XCTAssertEqual(durable?.snapshot.items.first?.revision, 2)
    await server.replace(snapshot(revision: 1, role: .viewer))
    let restricted = try await reopened.synchronize(key, with: server)
    XCTAssertEqual(restricted.snapshot.role, .viewer)
    try await expect(.readOnly) { try await reopened.setPacked(false, item: item, in: key) }
  }
  func testLostFinalAcknowledgementReconciles() async throws {
    let s = try await seeded()
    for n in 0..<6 {
      await server.use(n == 5 ? .lostReply : .timeout)
      try await expect(.unavailable) {
        try await s.synchronize(key, with: self.server, now: now.addingTimeInterval(Double(n * 90)))
      }
    }
    await server.use(.online)
    let state = try await s.synchronize(key, with: server)
    XCTAssertTrue(state.snapshot.items[0].packed)
    XCTAssertNil(state.failed[item])
  }
  func testUndoAfterTimeoutReconcilesLateCommitAcrossRestart() async throws {
    let s = try await seeded()
    await server.use(.timeout)
    try await expect(.unavailable) { try await s.synchronize(key, with: self.server, now: now) }
    try await s.setPacked(false, item: item, in: key)
    let restarted = try await store()
    await server.use(.online)
    // Fetch still sees rev 1 / false, but the sent request stays tracked until
    // the server ledger resolves it and reconciles the follow-up undo.
    let mid = try await restarted.synchronize(key, with: server, now: now.addingTimeInterval(10))
    XCTAssertEqual(mid.pending[item], false)
    let final = try await restarted.synchronize(key, with: server, now: now.addingTimeInterval(10))
    XCTAssertFalse(final.snapshot.items[0].packed)
    XCTAssertEqual(final.snapshot.items[0].revision, 3)
    XCTAssertTrue(final.pending.isEmpty)
    let sent = await server.requests
    XCTAssertEqual(sent.map(\.value), [true, true, false])
    XCTAssertEqual(Set(sent.prefix(2).map(\.id)).count, 1)
  }

  func testFailedPurgeBlocksAccountSwitchUntilRetried() async throws {
    let s = try await seeded()
    let otherUser = ChecklistKey(user: UUID(), trip: key.trip)
    try sql(
      "CREATE TRIGGER fail_delete BEFORE DELETE ON checklist BEGIN SELECT RAISE(ABORT,'test'); END;"
    )
    try await expect(.storage) { try await s.logout(userID: key.user) }
    try await expect(.storage) { try await s.open(otherUser) }
    try sql("DROP TRIGGER fail_delete")
    try await s.open(otherUser)
    let reopened = try await store()
    let purged = try await reopened.state(key)
    XCTAssertNil(purged)
  }

  private func store(_ scope: ChecklistKey = key) async throws -> ChecklistStore {
    let s = try ChecklistStore(directory: directory)
    try await s.open(scope)
    return s
  }
  private func seeded() async throws -> ChecklistStore {
    let s = try await store()
    try await s.synchronize(key, with: server)
    try await s.setPacked(true, item: item, in: key)
    return s
  }
  private func expect(_ error: OfflineError, _ action: () async throws -> Void) async throws {
    do {
      try await action()
      XCTFail("expected rejection")
    } catch let e as OfflineError { XCTAssertEqual(e, error) }
  }
  override func tearDown() async throws { try? FileManager.default.removeItem(at: directory) }

  #if os(Linux)
    func testKilledProcess() async throws {
      if let path = ProcessInfo.processInfo.environment["MP_CRASH_WRITER"] {
        let db = try ChecklistStore(directory: URL(fileURLWithPath: path))
        try await db.open(key)
        try await db.synchronize(key, with: server)
        try await db.setPacked(true, item: item, in: key)
        kill(getpid(), SIGKILL)
        return XCTFail("child should have terminated")
      }
      let child = Process()
      child.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
      child.arguments = ["MockPackerDataTests.ChecklistTests/testKilledProcess"]
      child.environment = ProcessInfo.processInfo.environment.merging([
        "MP_CRASH_WRITER": directory.path
      ]) { _, new in new }
      child.standardOutput = FileHandle.nullDevice
      try child.run()
      child.waitUntilExit()
      XCTAssertEqual(child.terminationReason, .uncaughtSignal)
      XCTAssertEqual(child.terminationStatus, SIGKILL)
      let s = try await store()
      let state = try await s.state(key)
      XCTAssertEqual(state?.pending[item], true)
      XCTAssertEqual(state?.snapshot.items.first?.packed, false)
    }
  #endif

  func testOfflineAndCoalescing() async throws {
    let s = try await seeded()
    await server.use(.offline)
    try await expect(.unavailable) { try await s.synchronize(key, with: self.server) }
    let reopened = try await store()
    let state = try await reopened.setPacked(true, item: item, in: key)
    XCTAssertEqual(state.pending, [item: true])
    let undone = try await reopened.setPacked(false, item: item, in: key)
    XCTAssertTrue(undone.pending.isEmpty)
    XCTAssertEqual(undone.snapshot.refreshedAt, now)
  }
  func testRetryPreservesIDAndBackoff() async throws {
    let s = try await seeded()
    await server.use(.timeout)
    try await expect(.unavailable) { try await s.synchronize(key, with: self.server, now: now) }
    let restarted = try await store()
    let waiting = try await restarted.synchronize(key, with: server, now: now.addingTimeInterval(1))
    XCTAssertEqual(waiting.nextRetry, now.addingTimeInterval(2))
    await server.use(.online)
    let done = try await restarted.synchronize(key, with: server, now: now.addingTimeInterval(2))
    let requests = await server.requests
    XCTAssertEqual(requests.count, 2)
    XCTAssertEqual(requests.first, requests.last)
    XCTAssertEqual(done.snapshot.items.first?.packed, true)
    XCTAssertTrue(done.pending.isEmpty)
  }
  func testLostAcknowledgement() async throws {
    let s = try await seeded()
    await server.use(.lostReply)
    try await expect(.unavailable) { try await s.synchronize(key, with: self.server) }
    let confirmed = try await s.synchronize(key, with: server)
    let sent = await server.requests
    XCTAssertEqual(sent.count, 1)
    XCTAssertTrue(confirmed.pending.isEmpty)
    XCTAssertTrue(confirmed.snapshot.items[0].packed)
  }
  func testExhaustion() async throws {
    let s = try await seeded()
    await server.use(.timeout)
    for n in 0..<6 {
      try await expect(.unavailable) {
        try await s.synchronize(key, with: self.server, now: now.addingTimeInterval(Double(n * 90)))
      }
    }
    let state = try await s.synchronize(key, with: server)
    XCTAssertEqual(state.failed[item], .retriesExhausted)
    XCTAssertTrue(state.pending.isEmpty)
    let requests = await server.requests
    XCTAssertEqual(Set(requests.map(\.id)).count, 1)
  }
  func testOtherDeviceAndRemoval() async throws {
    let s = try await seeded()
    await server.replace(snapshot(revision: 3))
    let result = try await s.synchronize(key, with: server)
    XCTAssertEqual(result.failed[item], .conflict)
    XCTAssertFalse(result.displayedPacked(result.snapshot.items[0]))
    try await s.setPacked(true, item: item, in: key)
    await server.replace(snapshot(removed: true))
    let removed = try await s.synchronize(key, with: server)
    XCTAssertEqual(removed.failed[item], .removed)
    let sent = await server.requests
    XCTAssertTrue(sent.isEmpty)
  }
  func testRoleDowngrade() async throws {
    let s = try await seeded()
    await server.replace(snapshot(role: .viewer))
    let result = try await s.synchronize(key, with: server)
    XCTAssertEqual(result.failed[item], .permission)
    try await expect(.readOnly) { try await s.setPacked(true, item: item, in: key) }
    let sent = await server.requests
    XCTAssertTrue(sent.isEmpty)
  }
  func testRevocationPurges() async throws {
    let s = try await seeded()
    await server.use(.revoked)
    try await expect(.revoked) { try await s.synchronize(key, with: self.server) }
    try await expect(.wrongScope) { _ = try await s.state(key) }
    let reopened = try await store()
    let state = try await reopened.state(key)
    XCTAssertNil(state)
  }
  func testAccountAndTripBoundaries() async throws {
    let s = try await seeded()
    for other in [
      ChecklistKey(user: UUID(), trip: key.trip), ChecklistKey(user: key.user, trip: UUID()),
    ] {
      try await s.open(other)
      try await expect(.wrongScope) { _ = try await s.state(key) }
      let empty = try await s.state(other)
      XCTAssertNil(empty)
      try await expect(.wrongScope) { try await s.synchronize(other, with: self.server) }
    }
    try await s.open(key)
    try await s.logout()
    let reopened = try await store()
    let empty = try await reopened.state(key)
    XCTAssertNil(empty)
  }
  func testChangeDuringSend() async throws {
    let s = try await seeded()
    await server.use(.paused)
    let task = Task { try await s.synchronize(key, with: server) }
    await server.pauseUntilStarted()
    try await expect(.syncInProgress) { try await s.synchronize(key, with: self.server) }
    try await s.setPacked(false, item: item, in: key)
    await server.resume()
    let intermediate = try await task.value
    XCTAssertEqual(intermediate.pending[item], false)
    await server.use(.online)
    let done = try await s.synchronize(key, with: server)
    XCTAssertFalse(done.snapshot.items[0].packed)
    let sent = await server.requests
    XCTAssertEqual(sent.map(\.value), [true, false])
    XCTAssertEqual(Set(sent.map(\.id)).count, 2)
  }
  func testLogoutDuringSend() async throws {
    let s = try await seeded()
    await server.use(.paused)
    let task = Task { try await s.synchronize(key, with: server) }
    await server.pauseUntilStarted()
    try await s.logout()
    await server.resume()
    try await expect(.wrongScope) { _ = try await task.value }
    let restarted = try await store()
    let state = try await restarted.state(key)
    XCTAssertNil(state)
  }
  func testServerRejection() async throws {
    let s = try await seeded()
    await server.use(.forbidden)
    let result = try await s.synchronize(key, with: server)
    XCTAssertEqual(result.failed[item], .permission)
    try await s.setPacked(true, item: item, in: key)
    await server.use(.conflict)
    let conflict = try await s.synchronize(key, with: server)
    XCTAssertEqual(conflict.failed[item], .conflict)
  }
  private func sql(_ statement: String) throws {
    let folder = directory.appendingPathComponent("MockPackerChecklists")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    var db: OpaquePointer?
    defer { sqlite3_close(db) }
    guard sqlite3_open(folder.appendingPathComponent("packing.sqlite").path, &db) == SQLITE_OK,
      sqlite3_exec(db, statement, nil, nil, nil) == SQLITE_OK
    else { throw OfflineError.storage }
  }
  func testMigration() async throws {
    let blob = try JSONEncoder().encode(snapshot()).map { String(format: "%02x", $0) }.joined()
    try sql(
      "CREATE TABLE checklist(account TEXT,trip TEXT,snapshot BLOB,PRIMARY KEY(account,trip)); INSERT INTO checklist VALUES ('\(key.user)','\(key.trip)',X'\(blob)'); PRAGMA user_version=1;"
    )
    let s = try await store()
    let migrated = try await s.state(key)
    XCTAssertEqual(migrated?.snapshot, snapshot())
    XCTAssertEqual(migrated?.pending.count, 0)
    try await s.setPacked(true, item: item, in: key)
  }
  func testFailedCommitHasNoOptimisticState() async throws {
    let s = try await store()
    try await s.synchronize(key, with: server)
    try sql(
      "CREATE TRIGGER fail_insert BEFORE INSERT ON checklist BEGIN SELECT RAISE(ABORT,'test'); END;"
    )
    try await expect(.storage) { try await s.setPacked(true, item: item, in: key) }
    let state = try await s.state(key)
    XCTAssertTrue(state?.pending.isEmpty == true)
    XCTAssertEqual(state?.snapshot.items.first?.packed, false)
  }
  func testLogoutBeforeOpeningAfterRestart() async throws {
    let first = try await seeded()
    let other = ChecklistKey(user: UUID(), trip: key.trip)
    try await first.open(other)
    await server.replace(snapshot(other))
    try await first.synchronize(other, with: server)
    let cold: any OfflineChecklistService = try ChecklistStore(directory: directory)
    try await cold.logout(userID: key.user)
    let reopened = try await store()
    let removed = try await reopened.state(for: key)
    XCTAssertNil(removed)
    try await reopened.open(other)
    let retained = try await reopened.state(for: other)
    XCTAssertNotNil(retained)
    do {
      try await reopened.synchronize(key: other)
      XCTFail()
    } catch RepositoryError.missingCapability {}
  }
  func testRequestLedgerChecksBeforeRevisionAndRejectsChangedPayload() async throws {
    let id = UUID()
    let request = PackingRequest(id: id, key: key, item: item, value: true, expectedRevision: 1)
    await server.use(.lostReply)
    try await expect(.unavailable) { _ = try await self.server.apply(request) }
    await server.use(.online)
    guard case .accepted(let ack) = try await server.apply(request) else { return XCTFail() }
    XCTAssertEqual(ack.revision, 2)
    let mismatch = PackingRequest(id: id, key: key, item: item, value: false, expectedRevision: 1)
    try await expect(.invalidReply) { _ = try await self.server.apply(mismatch) }
    guard
      case .conflict = try await server.apply(
        .init(id: UUID(), key: key, item: item, value: false, expectedRevision: 1))
    else { return XCTFail() }
    await server.use(.revoked)
    try await expect(.revoked) { _ = try await self.server.apply(request) }
  }
  func testCorruptOutboxIsNotSilentlyDiscarded() async throws {
    let s = try await seeded()
    try sql("UPDATE checklist SET outbox=X'00'")
    try await expect(.storage) { _ = try await s.state(key) }
  }
  func testNewerSchemaRefused() async throws {
    try sql("PRAGMA user_version=3")
    try await expect(.newerSchema) { _ = try await self.store() }
  }
}
