import Foundation

/// Shared offline port. This is NOT a declaration that server replay exists.
/// Data should adapt its durable SQLite store to these types, not expose internals to UI.
public struct ChecklistKey: Codable, Equatable, Sendable {
    public let user: UUID
    public let trip: UUID
    public init(user: UUID, trip: UUID) { self.user = user; self.trip = trip }
}
public struct ChecklistItem: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let name: String
    public let category: String
    public let quantity: Int
    public let packed: Bool
    public let revision: Int64
    public init(id: UUID, name: String, category: String, quantity: Int, packed: Bool, revision: Int64) {
        self.id = id; self.name = name; self.category = category; self.quantity = quantity
        self.packed = packed; self.revision = revision
    }
}
public struct ChecklistSnapshot: Codable, Equatable, Sendable {
    public let key: ChecklistKey
    public let items: [ChecklistItem]
    public let role: TripRole
    public let refreshedAt: Date
    public init(key: ChecklistKey, items: [ChecklistItem], role: TripRole, refreshedAt: Date) {
        self.key = key; self.items = items; self.role = role; self.refreshedAt = refreshedAt
    }
}
public struct PackingRequest: Codable, Equatable, Sendable {
    public let id: UUID
    public let key: ChecklistKey
    public let item: UUID
    public let value: Bool
    public let expectedRevision: Int64
    public init(id: UUID, key: ChecklistKey, item: UUID, value: Bool, expectedRevision: Int64) {
        self.id = id; self.key = key; self.item = item; self.value = value; self.expectedRevision = expectedRevision
    }
}
public enum SyncFailure: String, Codable, Sendable { case conflict, removed, permission, retriesExhausted }
public struct ChecklistState: Sendable {
    public let snapshot: ChecklistSnapshot
    public let pending: [UUID: Bool]
    public let failed: [UUID: SyncFailure]
    public let nextRetry: Date?
    public init(snapshot: ChecklistSnapshot, pending: [UUID: Bool], failed: [UUID: SyncFailure], nextRetry: Date?) {
        self.snapshot = snapshot; self.pending = pending; self.failed = failed; self.nextRetry = nextRetry
    }
    public func displayedPacked(_ item: ChecklistItem) -> Bool { pending[item.id] ?? item.packed }
}
public enum ApplyResult: Sendable { case accepted(ChecklistItem), conflict, forbidden }
public protocol ChecklistRemote: Sendable {
    func fetch(_ key: ChecklistKey) async throws -> ChecklistSnapshot
    /// Atomic absolute set, expected revision and durable request-ID deduplication.
    func apply(_ request: PackingRequest) async throws -> ApplyResult
}
public protocol OfflineChecklistService: Sendable {
    func state(for key: ChecklistKey) async throws -> ChecklistState?
    func setPacked(itemID: UUID, value: Bool, key: ChecklistKey) async throws
    func synchronize(key: ChecklistKey) async throws
    /// Clears this person's rows and nobody else's. Must work after a relaunch, before any
    /// trip was opened.
    func logout(userID: UUID) async throws
}
