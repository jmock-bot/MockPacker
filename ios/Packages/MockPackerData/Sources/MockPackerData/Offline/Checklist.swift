import Foundation

public enum OfflineError: Error, Equatable {
  case storage, newerSchema, wrongScope, noSnapshot, missingItem, readOnly, syncInProgress,
    invalidReply, revoked, unavailable
}
public struct ChecklistKey: Codable, Equatable, Sendable {
  public let user: UUID
  public let trip: UUID
  public init(user: UUID, trip: UUID) {
    self.user = user
    self.trip = trip
  }
}

public struct ChecklistItem: Codable, Equatable, Sendable {
  public let id: UUID
  public let name: String
  public let category: String
  public let quantity: Int
  public let packed: Bool
  public let revision: Int64
  public init(
    id: UUID, name: String, category: String, quantity: Int, packed: Bool, revision: Int64
  ) {
    self.id = id
    self.name = name
    self.category = category
    self.quantity = quantity
    self.packed = packed
    self.revision = revision
  }
}

public struct ChecklistSnapshot: Codable, Equatable, Sendable {
  public let key: ChecklistKey
  public let items: [ChecklistItem]
  public let role: String
  public let refreshedAt: Date
  public init(key: ChecklistKey, items: [ChecklistItem], role: String, refreshedAt: Date) {
    self.key = key
    self.items = items
    self.role = role
    self.refreshedAt = refreshedAt
  }
}

public struct PackingRequest: Codable, Equatable, Sendable {
  public let id: UUID
  public let key: ChecklistKey
  public let item: UUID
  public let value: Bool
  public let expectedRevision: Int64
}

public enum SyncFailure: String, Codable, Sendable {
  case conflict, removed, permission, retriesExhausted
}
public struct ChecklistState: Sendable {
  public let snapshot: ChecklistSnapshot
  public let pending: [UUID: Bool]
  public let failed: [UUID: SyncFailure]
  public let nextRetry: Date?
  public func displayedPacked(_ item: ChecklistItem) -> Bool { pending[item.id] ?? item.packed }
}

/// Only bind after a server operation supports atomic revision checks and request IDs.
/// The remote must authorize the key for every call, including retries.
public protocol ChecklistRemote: Sendable {
  func fetch(_ key: ChecklistKey) async throws -> ChecklistSnapshot
  func apply(_ request: PackingRequest) async throws -> ApplyResult
}
public enum ApplyResult: Sendable {
  case accepted(ChecklistItem)
  case conflict, forbidden
}

struct Pending: Codable {
  let request: PackingRequest
  var desired: Bool
  var attempts = 0
  var retryAt: Date?
  var failure: SyncFailure?
  init(_ item: ChecklistItem, value: Bool, key: ChecklistKey) {
    request = .init(
      id: UUID(), key: key, item: item.id, value: value, expectedRevision: item.revision)
    desired = value
  }
}

struct Cache {
  var snapshot: ChecklistSnapshot
  var pending: [Pending]
  var writable: Bool { ["owner", "organizer", "traveler"].contains(snapshot.role) }
  var state: ChecklistState {
    var values: [UUID: Bool] = [:]
    var failures: [UUID: SyncFailure] = [:]
    for change in pending {
      if let failure = change.failure {
        failures[change.request.item] = failure
      } else {
        values[change.request.item] = change.desired
      }
    }
    return .init(
      snapshot: snapshot, pending: values, failed: failures,
      nextRetry: pending.compactMap { $0.failure == nil ? $0.retryAt : nil }.min())
  }
  mutating func set(_ id: UUID, to value: Bool) throws {
    guard writable else { throw OfflineError.readOnly }
    guard let item = snapshot.items.first(where: { $0.id == id }) else {
      throw OfflineError.missingItem
    }
    if let i = pending.firstIndex(where: { $0.request.item == id }) {
      if pending[i].failure == nil && pending[i].attempts > 0 {
        // An in-flight or ambiguous write is immutable. Retain any later intent separately.
        pending[i].desired = value
        return
      }
      if pending[i].failure == nil && pending[i].desired == value { return }
      pending.remove(at: i)
    }
    if item.packed != value { pending.append(Pending(item, value: value, key: snapshot.key)) }
  }
  mutating func refresh(_ fresh: ChecklistSnapshot) throws {
    guard snapshot.key == fresh.key, Set(fresh.items.map(\.id)).count == fresh.items.count else {
      throw OfflineError.invalidReply
    }
    let roleChanged = snapshot.role != fresh.role
    // A delayed read must not roll back an acknowledged edit. Only keep newer
    // versions of rows still present; absence in a complete fetch means removal.
    let previous = Dictionary(uniqueKeysWithValues: snapshot.items.map { ($0.id, $0) })
    let items = fresh.items.map { row in
      if let known = previous[row.id], known.revision > row.revision { return known }
      return row
    }
    snapshot = .init(key: fresh.key, items: items, role: fresh.role, refreshedAt: fresh.refreshedAt)
    let rows = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
    pending = pending.compactMap { change in
      var next = change
      guard writable && !roleChanged else {
        next.failure = .permission
        return next
      }
      guard let row = rows[change.request.item] else {
        next.failure = .removed
        return next
      }
      // The final retry may have committed even when its response was lost.
      if change.failure == .retriesExhausted,
        row.revision > change.request.expectedRevision, row.packed == change.desired
      {
        return nil
      }
      guard change.failure == nil else { return change }
      // This also covers an undo after a timeout: never replay the superseded
      // request when the server already reflects the latest local intent.
      if row.packed == change.desired { return nil }
      if row.revision != change.request.expectedRevision { next.failure = .conflict }
      return next
    }
  }
  mutating func finish(_ request: PackingRequest, result: ApplyResult) throws {
    guard let i = pending.firstIndex(where: { $0.request.id == request.id }) else { return }
    switch result {
    case .conflict: pending[i].failure = .conflict
    case .forbidden: pending[i].failure = .permission
    case .accepted(let item):
      guard item.id == request.item, item.revision > request.expectedRevision,
        item.packed == request.value,
        let row = snapshot.items.firstIndex(where: { $0.id == item.id })
      else { throw OfflineError.invalidReply }
      var rows = snapshot.items
      rows[row] = item
      snapshot = .init(
        key: snapshot.key, items: rows, role: snapshot.role, refreshedAt: snapshot.refreshedAt)
      let desired = pending.remove(at: i).desired
      if desired != item.packed { pending.append(Pending(item, value: desired, key: snapshot.key)) }
    }
  }
}
