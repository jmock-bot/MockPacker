import Foundation

public enum Resource: String, CaseIterable, Sendable {
  case trips, profiles
  case members = "trip_members"
  case stops = "trip_stops"
  case activities
  case packing = "packing_items"
  case outfits, themes, votes
  case chat = "chat_messages"
  case photos, comments, reactions, notifications
  case feed = "trip_feed"
  case shipments
  var path: String { "rest/v1/" + rawValue }
  func filters(_ scope: Scope) throws -> [URLQueryItem] {
    switch self {
    case .profiles: return [.eq("id", scope.user.uuidString)]
    case .notifications: return [.eq("user_id", scope.user.uuidString)]
    case .trips: return scope.trip.map { [.eq("id", $0.uuidString)] } ?? []
    default: return [.eq("trip_id", try scope.tripID())]
    }
  }
}
public struct ChatCursor: Sendable {
  let timestamp: String, id: UUID
  public init(createdAt: String, id: UUID) throws {
    // Keep Postgres microseconds. Re-encoding via Date loses the tie boundary.
    guard
      createdAt.range(
        of: #"^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]{1,6})?(Z|\+00:00)$"#,
        options: .regularExpression) != nil
    else { throw ServiceError.invalidInput }
    timestamp = createdAt.replacingOccurrences(of: "+00:00", with: "Z")
    self.id = id
  }
}

public struct ImportedLine: Encodable, Sendable {
  let author_name: String?, body: String
  public init(sender: String?, body: String) {
    author_name = sender
    self.body = body
  }
}

extension Gateway {
  public func rows<Row: Decodable & Sendable>(
    _ resource: Resource, in scope: Scope, as type: Row.Type, offset: Int = 0, limit: Int = 100
  ) async throws -> [Row] {
    guard resource != .chat, offset >= 0, (1...500).contains(limit) else {
      throw ServiceError.invalidInput
    }
    var query = try resource.filters(scope)
    let order = [.feed, .notifications].contains(resource) ? "created_at.desc,id.desc" : "id.asc"
    query += [
      .init(name: "order", value: order), .init(name: "limit", value: String(limit)),
      .init(name: "offset", value: String(offset)),
    ]
    return try JSONDecoder().decode(
      [Row].self, from: await request(scope, resource.path, query: query))
  }
  public func chat<Row: Decodable & Sendable>(
    in scope: Scope, before cursor: ChatCursor? = nil, limit: Int = 50, as type: Row.Type
  ) async throws -> [Row] {
    guard (1...100).contains(limit) else { throw ServiceError.invalidInput }
    var query = try Resource.chat.filters(scope)
    query += [
      .init(name: "order", value: "created_at.desc,id.desc"),
      .init(name: "limit", value: String(limit)),
    ]
    if let c = cursor {
      query.append(
        .init(
          name: "or",
          value:
            "(created_at.lt.\(c.timestamp),and(created_at.eq.\(c.timestamp),id.lt.\(c.id.uuidString)))"
        ))
    }
    return try JSONDecoder().decode(
      [Row].self, from: await request(scope, Resource.chat.path, query: query))
  }
  public func sendMessage(_ text: String, in scope: Scope) async throws {
    let payload = [
      "trip_id": try scope.tripID(), "author_id": scope.user.uuidString, "kind": "message",
      "body": text,
    ]
    _ = try await mutate(.chat, in: scope, method: "POST", payload: JSONEncoder().encode(payload))
  }
  public func redeem(_ code: String, in scope: Scope) async throws -> UUID {
    let data = try await request(
      scope, "rest/v1/rpc/redeem_trip_invite", method: "POST",
      body: JSONEncoder().encode(["p_code": code]))
    return try JSONDecoder().decode(UUID.self, from: data)
  }
  public func inviteCode(member: UUID, in scope: Scope) async throws -> String {
    let data = try await request(
      scope, "rest/v1/rpc/trip_invite_code", method: "POST",
      body: JSONEncoder().encode(["p_member": member]))
    return try JSONDecoder().decode(String.self, from: data)
  }
  public func importChat(_ lines: [ImportedLine], in scope: Scope) async throws {
    struct Input: Encodable { let p_trip: String, p_lines: [ImportedLine] }
    guard (1...2000).contains(lines.count) else { throw ServiceError.invalidInput }
    let payload = Input(p_trip: try scope.tripID(), p_lines: lines)
    _ = try await request(
      scope, "rest/v1/rpc/import_trip_chat", method: "POST", body: JSONEncoder().encode(payload))
  }
  public func seedDemo(in scope: Scope) async throws -> UUID {
    let data = try await request(
      scope, "rest/v1/rpc/seed_demo_trip", method: "POST", body: Data("{}".utf8))
    return try JSONDecoder().decode(UUID.self, from: data)
  }

  private func mutate(
    _ table: Resource, in scope: Scope, method: String, id: UUID? = nil, payload: Data? = nil
  ) async throws -> UUID {
    var filters: [URLQueryItem] = []
    if let id {
      filters = try table.filters(scope)
      filters.append(.eq("id", id.uuidString))
    }
    let data = try await request(scope, table.path, method: method, query: filters, body: payload)
    struct Result: Decodable { let id: UUID }
    let rows = try JSONDecoder().decode([Result].self, from: data)
    guard rows.count == 1, let result = rows.first, id == nil || id == result.id else {
      throw ServiceError.accessDenied
    }
    return result.id
  }

  // Encode contract write projections, never whole DB records. RLS remains authoritative.
  public func insert(_ table: Resource, fields: some Encodable & Sendable, in scope: Scope)
    async throws -> UUID
  {
    guard ![.profiles, .chat, .notifications, .feed, .trips].contains(table) else {
      throw ServiceError.invalidInput
    }
    var object = try writable(fields)
    object["trip_id"] = try scope.tripID()
    switch table {
    case .comments: object["author_id"] = scope.user.uuidString
    case .votes, .reactions: object["user_id"] = scope.user.uuidString
    case .photos: object["uploaded_by"] = scope.user.uuidString
    case .packing, .outfits, .themes: object["created_by"] = scope.user.uuidString
    default: break
    }
    return try await mutate(
      table, in: scope, method: "POST", payload: JSONSerialization.data(withJSONObject: object))
  }
  public func update(
    _ table: Resource, id: UUID, fields: some Encodable & Sendable, in scope: Scope
  ) async throws {
    guard ![.chat, .feed, .votes, .reactions].contains(table) else {
      throw ServiceError.invalidInput
    }
    let object = try writable(fields)
    if table == .notifications && Set(object.keys) != ["read_at"] {
      throw ServiceError.invalidInput
    }
    _ = try await mutate(
      table, in: scope, method: "PATCH", id: id,
      payload: JSONSerialization.data(withJSONObject: object))
  }
  public func remove(_ table: Resource, id: UUID, in scope: Scope) async throws {
    guard ![.chat, .feed, .profiles, .trips, .notifications].contains(table) else {
      throw ServiceError.invalidInput
    }
    _ = try await mutate(table, in: scope, method: "DELETE", id: id)
  }
  private func writable(_ fields: some Encodable) throws -> [String: Any] {
    let reserved: Set<String> = [
      "id", "trip_id", "owner_id", "user_id", "author_id", "author_name", "created_by",
      "uploaded_by", "uploader_name", "joined", "invite_code", "invite_expires_at", "created_at",
      "is_demo",
    ]
    guard
      let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(fields))
        as? [String: Any], !object.isEmpty, reserved.isDisjoint(with: object.keys)
    else { throw ServiceError.invalidInput }
    return object
  }
  // Use a caller-persisted ID. If response is lost, verify ownership before resuming.
  public func createTrip(id: UUID, fields: some Encodable & Sendable, in scope: Scope) async throws
    -> UUID
  {
    guard scope.trip == nil else { throw ServiceError.invalidInput }
    var object = try writable(fields)
    object["owner_id"] = scope.user.uuidString
    object["id"] = id.uuidString
    return try await mutate(
      .trips, in: scope, method: "POST", payload: JSONSerialization.data(withJSONObject: object))
  }
  public func ownsTrip(_ id: UUID, in scope: Scope) async throws -> Bool {
    let data = try await request(
      scope, Resource.trips.path,
      query: [
        .eq("id", id.uuidString), .eq("owner_id", scope.user.uuidString),
        .init(name: "select", value: "id"),
      ])
    return try JSONDecoder().decode([[String: UUID]].self, from: data).first?["id"] == id
  }
}
