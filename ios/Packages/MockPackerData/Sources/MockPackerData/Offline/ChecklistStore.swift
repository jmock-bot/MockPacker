import Foundation
import MockPackerContracts
import Supabase

/// One store per signed-in application, not per view. Lock before changing sessions.
public actor ChecklistStore: OfflineChecklistService {
  public func state(for key: ChecklistKey) throws -> ChecklistState? { try state(key) }
  public func setPacked(itemID: UUID, value: Bool, key: ChecklistKey) throws {
    try setPacked(value, item: itemID, in: key)
  }
  public func synchronize(key: ChecklistKey) async throws {
    try check(key)
    // Live binding must not fall back to a PATCH or anonymous synthetic success.
    throw RepositoryError.missingCapability
  }
  public func logout(userID: UUID) throws {
    // Works on cold launch without first selecting a trip. Never lock a different user.
    if active?.user == userID { lock() }
    do {
      try db.purgeAccount(userID)
      failedPurges.remove(userID)
      if accountToPurge == userID { accountToPurge = nil }
    } catch {
      failedPurges.insert(userID)
      throw error
    }
  }
  private let db: ChecklistDatabase
  private var active: ChecklistKey?
  // Cleanup identity only. A lock removes access immediately, not the logout target.
  private var accountToPurge: UUID?
  // Accounts whose logout purge failed and must finish before another account opens.
  private var failedPurges: Set<UUID> = []
  private var session: NativeSession?
  private var generation = UUID()
  private var syncing = false
  public init(directory: URL) throws { db = try ChecklistDatabase(directory: directory) }

  /// Offline restart can use the SDK's local Keychain identity; this is not remote authorization.
  public func open(trip: UUID, session: NativeSession) throws -> ChecklistKey {
    lock()
    guard let user = session.client.auth.currentSession?.user.id else {
      throw OfflineError.wrongScope
    }
    let key = try open(.init(user: user, trip: trip))
    self.session = session
    return key
  }
  @discardableResult
  func open(_ key: ChecklistKey) throws -> ChecklistKey {
    lock()
    try drainFailedPurges()
    accountToPurge = key.user
    active = key
    return key
  }
  public func lock() {
    session = nil
    active = nil
    generation = UUID()
    syncing = false
  }
  public func logout() throws {
    lock()
    if let user = accountToPurge {
      failedPurges.insert(user)
    }
    try drainFailedPurges()
    accountToPurge = nil
  }
  private func drainFailedPurges() throws {
    for user in failedPurges {
      try db.purgeAccount(user)
      failedPurges.remove(user)
      if accountToPurge == user { accountToPurge = nil }
    }
  }
  public func revoke(_ key: ChecklistKey) throws {
    if active == key { lock() }
    try db.purge(key)
  }
  private func check(_ key: ChecklistKey, _ ticket: UUID? = nil) throws {
    if let session, session.client.auth.currentSession?.user.id != active?.user {
      lock()
      throw OfflineError.wrongScope
    }
    guard active == key, ticket == nil || generation == ticket else {
      throw OfflineError.wrongScope
    }
  }
  public func state(_ key: ChecklistKey) throws -> ChecklistState? {
    try check(key)
    return try db.load(key)?.state
  }
  @discardableResult
  public func setPacked(_ value: Bool, item: UUID, in key: ChecklistKey) throws -> ChecklistState {
    try check(key)
    return try db.update(key) { cache in
      guard var current = cache else { throw OfflineError.noSnapshot }
      try current.set(item, to: value)
      cache = current
      return current.state
    }
  }
  private func reconcile(_ fresh: ChecklistSnapshot, _ key: ChecklistKey) throws {
    guard fresh.key == key else { throw OfflineError.wrongScope }
    try db.update(key) { cache in
      var current = cache ?? Cache(snapshot: fresh, pending: [])
      try current.refresh(fresh)
      cache = current
    }
  }

  /// Foreground sync: verify membership and revisions, process one bounded batch,
  /// then read back the authoritative list. Network errors leave durable work.
  @discardableResult
  func synchronize(_ key: ChecklistKey, with remote: any ChecklistRemote, now: Date = Date())
    async throws -> ChecklistState
  {
    try check(key)
    guard !syncing else { throw OfflineError.syncInProgress }
    syncing = true
    let ticket = generation
    defer { if ticket == generation { syncing = false } }
    do {
      let fresh = try await remote.fetch(key)
      try check(key, ticket)
      try Task.checkCancellation()
      try reconcile(fresh, key)
      let batch = try db.load(key)?.pending ?? []
      var sent = false
      for change in batch.lazy.filter({ $0.failure == nil && ($0.retryAt ?? .distantPast) <= now })
        .prefix(100)
      {
        try Task.checkCancellation()
        let request = change.request
        let ready = try db.update(key) { cache in
          guard let i = cache?.pending.firstIndex(where: { $0.request.id == request.id }) else {
            return false
          }
          cache?.pending[i].attempts += 1
          return true
        }
        if !ready { continue }
        sent = true
        let result: ApplyResult
        do { result = try await remote.apply(request) } catch OfflineError.revoked {
          throw OfflineError.revoked
        } catch is CancellationError {
          throw CancellationError()
        } catch {
          try check(key, ticket)
          try db.update(key) { cache in
            guard let i = cache?.pending.firstIndex(where: { $0.request.id == request.id }) else {
              return
            }
            let attempts = cache?.pending[i].attempts ?? 1
            if attempts >= 6 {
              cache?.pending[i].failure = .retriesExhausted
            } else {
              cache?.pending[i].retryAt = now.addingTimeInterval(Double(1 << attempts))
            }
          }
          throw error
        }
        try check(key, ticket)
        try db.update(key) { cache in try cache?.finish(request, result: result) }
      }
      if sent {
        let latest = try await remote.fetch(key)
        try check(key, ticket)
        try reconcile(latest, key)
      }
      guard let state = try state(key) else { throw OfflineError.noSnapshot }
      return state
    } catch OfflineError.revoked {
      try check(key, ticket)
      try revoke(key)
      throw OfflineError.revoked
    }
  }
}
