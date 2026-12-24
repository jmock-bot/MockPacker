import Foundation
import MockPackerContracts

/// Immutable generation. Selecting a new trip invalidates every previous handle.
public struct NativeRepositories: TripService, PackingService, PlanningService, ProfileService,
  ShipmentService, NotificationService, CollaborationService
{
  let api: Gateway
  let active: Scope
  public init(gateway: Gateway, scope: Scope) {
    api = gateway
    active = scope
  }

  func checked<T: Sendable>(_ scope: TripScope, _ work: () async throws -> T) async throws -> T {
    guard scope.userID == active.user, scope.tripID == active.trip else {
      throw RepositoryError.staleScope
    }
    return try await account(scope.userID, work)
  }
  func account<T: Sendable>(_ user: UUID, _ work: () async throws -> T) async throws -> T {
    guard user == active.user else { throw RepositoryError.staleScope }
    do {
      try await api.validate(active)
      let value = try await work()
      try await api.validate(active)
      return value
    } catch is CancellationError { throw CancellationError() } catch let error as RepositoryError {
      throw error
    } catch let error as InvitationFailure { throw error } catch ServiceError.staleScope {
      throw RepositoryError.staleScope
    } catch ServiceError.invalidInput { throw RepositoryError.invalidInput } catch ServiceError
      .accessDenied
    { throw RepositoryError.accessDenied } catch ServiceError.missingCapability {
      throw RepositoryError.missingCapability
    } catch ServiceError.shipmentSavedBagPending(let shipment) {
      throw ServiceError.shipmentSavedBagPending(shipment)
    } catch ServiceError.http(409) { throw RepositoryError.conflict } catch is DecodingError {
      throw RepositoryError.invalidResponse
    } catch ServiceError.invalidResponse { throw RepositoryError.invalidResponse } catch {
      try Task.checkCancellation()
      throw RepositoryError.unavailable
    }
  }
  public func trips(userID: UUID, page: PageRequest) async throws -> [Trip] {
    guard active.trip == nil else { throw RepositoryError.staleScope }
    return try await account(userID) {
      try await api.rows(.trips, in: active, as: Trip.self, offset: page.offset, limit: page.limit)
    }
  }
  public func trip(in scope: TripScope) async throws -> Trip {
    try await checked(scope) {
      let rows = try await api.rows(.trips, in: active, as: Trip.self)
      guard rows.count == 1, let trip = rows.first, trip.id == scope.tripID else {
        throw RepositoryError.revokedMembership
      }
      return trip
    }
  }
  public func seedDemo(userID: UUID) async throws -> UUID {
    try await account(userID) { try await api.seedDemo(in: active) }
  }
  public func profile(userID: UUID) async throws -> Profile {
    try await account(userID) {
      let rows = try await api.rows(.profiles, in: active, as: Profile.self)
      guard rows.count == 1, let row = rows.first, row.id == userID else {
        throw RepositoryError.invalidResponse
      }
      return row
    }
  }
  public func notifications(userID: UUID, page: PageRequest) async throws -> [NotificationRow] {
    try await account(userID) {
      let rows = try await api.rows(
        .notifications, in: active, as: NotificationRow.self, offset: page.offset, limit: page.limit
      )
      guard rows.allSatisfy({ $0.userID == userID }) else { throw RepositoryError.invalidResponse }
      return rows
    }
  }
  public func markRead(id: UUID, userID: UUID, readAt: DatabaseTimestamp) async throws {
    try await account(userID) {
      try await api.update(.notifications, id: id, fields: ["read_at": readAt], in: active)
    }
  }
  public func packingItems(in scope: TripScope, page: PageRequest) async throws -> [PackingItem] {
    try await checked(scope) {
      let rows = try await api.rows(
        .packing, in: active, as: PackingItem.self, offset: page.offset, limit: page.limit)
      guard rows.allSatisfy({ $0.tripID == scope.tripID }) else {
        throw RepositoryError.invalidResponse
      }
      return rows
    }
  }
  public func stops(in scope: TripScope, page: PageRequest) async throws -> [TripStop] {
    try await checked(scope) {
      let rows = try await api.rows(
        .stops, in: active, as: TripStop.self, offset: page.offset, limit: page.limit)
      guard rows.allSatisfy({ $0.tripID == scope.tripID }) else {
        throw RepositoryError.invalidResponse
      }
      return rows
    }
  }
  public func activities(in scope: TripScope, page: PageRequest) async throws -> [Activity] {
    try await checked(scope) {
      let rows = try await api.rows(
        .activities, in: active, as: Activity.self, offset: page.offset, limit: page.limit)
      guard rows.allSatisfy({ $0.tripID == scope.tripID }) else {
        throw RepositoryError.invalidResponse
      }
      return rows
    }
  }
  public func outfits(in scope: TripScope, page: PageRequest) async throws -> [Outfit] {
    try await checked(scope) {
      let rows = try await api.rows(
        .outfits, in: active, as: Outfit.self, offset: page.offset, limit: page.limit)
      guard rows.allSatisfy({ $0.tripID == scope.tripID }) else {
        throw RepositoryError.invalidResponse
      }
      return rows
    }
  }
  public func themes(in scope: TripScope, page: PageRequest) async throws -> [Theme] {
    try await checked(scope) {
      let rows = try await api.rows(
        .themes, in: active, as: Theme.self, offset: page.offset, limit: page.limit)
      guard rows.allSatisfy({ $0.tripID == scope.tripID }) else {
        throw RepositoryError.invalidResponse
      }
      return rows
    }
  }
  public func shipments(in scope: TripScope, page: PageRequest) async throws -> [Shipment] {
    try await checked(scope) {
      let rows = try await api.rows(
        .shipments, in: active, as: Shipment.self, offset: page.offset, limit: page.limit)
      guard rows.allSatisfy({ $0.tripID == scope.tripID }) else {
        throw RepositoryError.invalidResponse
      }
      return rows
    }
  }
  public func members(in scope: TripScope, page: PageRequest) async throws -> [TripMember] {
    try await checked(scope) {
      let rows = try await api.rows(
        .members, in: active, as: TripMember.self, offset: page.offset, limit: page.limit)
      guard rows.allSatisfy({ $0.tripID == scope.tripID }) else {
        throw RepositoryError.invalidResponse
      }
      return rows
    }
  }
  public func comments(in scope: TripScope, page: PageRequest) async throws -> [CommentRow] {
    try await checked(scope) {
      let rows = try await api.rows(
        .comments, in: active, as: CommentRow.self, offset: page.offset, limit: page.limit)
      guard rows.allSatisfy({ $0.tripID == scope.tripID }) else {
        throw RepositoryError.invalidResponse
      }
      return rows
    }
  }
  public func photos(in scope: TripScope, page: PageRequest) async throws -> [Photo] {
    try await checked(scope) {
      let rows = try await api.rows(
        .photos, in: active, as: Photo.self, offset: page.offset, limit: page.limit)
      guard rows.allSatisfy({ $0.tripID == scope.tripID }) else {
        throw RepositoryError.invalidResponse
      }
      return rows
    }
  }
  public func votes(in scope: TripScope, page: PageRequest) async throws -> [Vote] {
    try await checked(scope) {
      let rows = try await api.rows(
        .votes, in: active, as: Vote.self, offset: page.offset, limit: page.limit)
      guard rows.allSatisfy({ $0.tripID == scope.tripID }) else {
        throw RepositoryError.invalidResponse
      }
      return rows
    }
  }
  public func reactions(in scope: TripScope, page: PageRequest) async throws -> [Reaction] {
    try await checked(scope) {
      let rows = try await api.rows(
        .reactions, in: active, as: Reaction.self, offset: page.offset, limit: page.limit)
      guard rows.allSatisfy({ $0.tripID == scope.tripID }) else {
        throw RepositoryError.invalidResponse
      }
      return rows
    }
  }
  public func feed(in scope: TripScope, page: PageRequest) async throws -> [FeedEntry] {
    try await checked(scope) {
      let rows = try await api.rows(
        .feed, in: active, as: FeedEntry.self, offset: page.offset, limit: page.limit)
      guard rows.allSatisfy({ $0.tripID == scope.tripID }) else {
        throw RepositoryError.invalidResponse
      }
      return rows
    }
  }
  public func addPackingItem(_ fields: PackingItemDraft, in scope: TripScope) async throws -> UUID {
    guard fields.qty > 0, !fields.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    else { throw RepositoryError.invalidInput }
    return try await checked(scope) { try await api.insert(.packing, fields: fields, in: active) }
  }
  public func updatePackingItem(id: UUID, fields: PackingItemPatch, in scope: TripScope)
    async throws
  {
    if let qty = fields.qty, qty < 1 { throw RepositoryError.invalidInput }
    try await checked(scope) { try await api.update(.packing, id: id, fields: fields, in: active) }
  }
  public func removePackingItem(id: UUID, in scope: TripScope) async throws {
    try await checked(scope) { try await api.remove(.packing, id: id, in: active) }
  }
  public func addMember(_ fields: MemberDraft, in scope: TripScope) async throws -> UUID {
    guard fields.role != .owner else { throw RepositoryError.invalidInput }
    return try await checked(scope) { try await api.insert(.members, fields: fields, in: active) }
  }
  public func changeRole(memberID: UUID, to role: TripRole, in scope: TripScope) async throws {
    guard role != .owner else { throw RepositoryError.invalidInput }
    try await checked(scope) {
      try await api.update(.members, id: memberID, fields: ["role": role], in: active)
    }
  }
  public func inviteCode(memberID: UUID, in scope: TripScope) async throws -> InviteCode {
    try await checked(scope) { try await InviteCode(api.inviteCode(member: memberID, in: active)) }
  }
  public func redeem(_ code: InviteCode, userID: UUID) async throws -> UUID {
    try await account(userID) { try await api.redeem(code.value, in: active) }
  }
  public func chat(in scope: TripScope, before: ChatCursor?, limit: Int) async throws -> ChatPage {
    guard (1...100).contains(limit) else { throw RepositoryError.invalidInput }
    return try await checked(scope) {
      let rows = try await api.chat(
        in: active, before: before, limit: limit + 1, as: ChatMessage.self)
      guard rows.allSatisfy({ $0.tripID == scope.tripID }) else {
        throw RepositoryError.invalidResponse
      }
      let page = Array(rows.prefix(limit))
      var cursor: ChatCursor?
      if rows.count > limit, let last = page.last {
        cursor = try ChatCursor(createdAt: last.createdAt, id: last.id)
      }
      return ChatPage(messages: page, nextCursor: cursor)
    }
  }
  public func sendMessage(_ body: String, in scope: TripScope) async throws {
    let text = body.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else { throw RepositoryError.invalidInput }
    try await checked(scope) { try await api.sendMessage(text, in: active) }
  }
  /// Append overlapping older keyset pages without re-sorting subsecond timestamps.
  public static func appendHistory(_ older: ChatPage, to newest: [ChatMessage], in scope: TripScope)
    throws -> [ChatMessage]
  {
    var seen = Set<UUID>()
    var result = [ChatMessage]()
    for row in newest + older.messages {
      guard row.tripID == scope.tripID else { throw RepositoryError.staleScope }
      if seen.insert(row.id).inserted { result.append(row) }
    }
    return result
  }
  public func importChat(_ lines: [ImportedLine], in scope: TripScope) async throws {
    try await checked(scope) { try await api.importChat(lines, in: active) }
  }
}
public enum InvitationFailure: Error, Equatable, Sendable { case expired, used, invalid }
