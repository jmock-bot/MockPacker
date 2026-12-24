import Foundation
import MockPackerContracts
import Supabase

extension Resource {
  static let published: Set<Resource> = [
    .members, .activities, .packing, .outfits, .themes, .votes, .photos, .comments, .reactions,
    .shipments, .feed, .chat,
  ]
}

actor ChangeBatch {
  private var tables = Set<Resource>()
  func record(_ table: Resource) { tables.insert(table) }
  func recordDelete(_ table: Resource) { tables.insert(table) }
  func reconnect() { tables.formUnion(Resource.published) }
  func drain() -> Set<Resource> {
    defer { tables.removeAll() }
    return tables
  }
}

extension Gateway {
  public func verifyMembership(in scope: Scope) async throws -> String {
    struct Membership: Decodable { let role: String }
    let query: [URLQueryItem] = [
      .eq("trip_id", try scope.tripID()), .eq("user_id", scope.user.uuidString),
      .eq("joined", "true"), .init(name: "select", value: "role"),
    ]
    let data = try await request(scope, Resource.members.path, query: query)
    let rows = try JSONDecoder().decode([Membership].self, from: data)
    guard rows.count == 1, let member = rows.first else {
      invalidate()
      throw ServiceError.accessDenied
    }
    return member.role
  }

  /// Recreate on foreground. Each emitted table needs an authoritative scoped fetch,
  /// including deletes: never apply untrusted event rows directly.
  public func changes(in scope: Scope) async throws -> AsyncThrowingStream<Set<Resource>, Error> {
    let trip = try scope.tripID()
    guard let native = auth as? NativeSession else { throw ServiceError.invalidConfiguration }
    _ = try await verifyMembership(in: scope)
    listener?.cancel()
    let client = native.client
    let channel = client.channel("trip:" + trip + ":" + UUID().uuidString)
    let batch = ChangeBatch()
    let streams = Resource.published.map { table in
      (
        table,
        channel.postgresChange(
          AnyAction.self, table: table.rawValue, filter: .eq("trip_id", value: trip))
      )
    }
    // A DELETE may contain no trip_id. Only invalidate the active scoped
    // resource; do not forward the payload or trust it for authorization.
    let deletes = Resource.published.map { table in
      (table, channel.postgresChange(DeleteAction.self, table: table.rawValue))
    }
    let (output, continuation) = AsyncThrowingStream<Set<Resource>, Error>.makeStream(
      bufferingPolicy: .bufferingNewest(1))
    let task = Task { [weak self] in
      do {
        var attempt = 0
        while true {
          try Task.checkCancellation()
          do {
            try await channel.subscribeWithError()
            break
          } catch {
            guard attempt < 4 else { throw RepositoryError.unavailable }
            try await Task.sleep(for: .seconds(1 << attempt))
            attempt += 1
            guard let self else { throw CancellationError() }
            _ = try await self.verifyMembership(in: scope)
          }
        }
        await batch.reconnect()
        try await withThrowingTaskGroup(of: Void.self) { group in
          for (table, stream) in streams {
            group.addTask {
              for await _ in stream { await batch.record(table) }
            }
          }
          for (table, stream) in deletes {
            group.addTask { for await _ in stream { await batch.recordDelete(table) } }
          }
          group.addTask {
            for await status in channel.statusChange where status == .subscribed {
              await batch.reconnect()
            }
          }
          defer { group.cancelAll() }
          var lastCheck = ContinuousClock.now
          while !Task.isCancelled {
            try await Task.sleep(for: .milliseconds(150))
            guard let self else { break }
            if lastCheck.duration(to: .now) >= .seconds(60) {
              await batch.reconnect()
              lastCheck = .now
            }
            let changed = await batch.drain()
            if changed.isEmpty { continue }
            if changed.contains(.members) {
              _ = try await self.verifyMembership(in: scope)
            } else {
              try await self.validate(scope)
            }
            if case .dropped(let prior) = continuation.yield(changed) {
              for table in prior.subtracting(changed) { await batch.record(table) }
            }
          }
        }
        continuation.finish()
      } catch { continuation.finish(throwing: error) }
      await client.removeChannel(channel)
    }
    listener = task
    continuation.onTermination = { _ in task.cancel() }
    return output
  }
}
extension NativeRepositories: TripSyncService {
  public func invalidations(in scope: TripScope) async throws -> AsyncThrowingStream<
    RealtimeInvalidation, any Error
  > {
    let source = try await checked(scope) { try await api.changes(in: active) }
    return AsyncThrowingStream { continuation in
      let task = Task {
        do {
          for try await tables in source {
            try await api.validate(active)
            for table in tables {
              guard let resource = TripResource(rawValue: table.rawValue) else { continue }
              continuation.yield(.init(scope: scope, resource: resource, change: .reconcile))
            }
          }
          continuation.finish()
        } catch ServiceError.accessDenied {
          continuation.finish(throwing: RepositoryError.revokedMembership)
        } catch ServiceError.staleScope {
          continuation.finish(throwing: RepositoryError.staleScope)
        } catch {
          if Task.isCancelled {
            continuation.finish()
          } else {
            continuation.finish(throwing: RepositoryError.unavailable)
          }
        }
      }
      continuation.onTermination = { _ in task.cancel() }
    }
  }
}
