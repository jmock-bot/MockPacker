import Foundation

/// Client scope is a guard against accidental cross-account UI state, not authorization.
public struct TripScope: Codable, Hashable, Sendable {
    public let userID: UUID
    public let tripID: UUID
    public init(userID: UUID, tripID: UUID) { self.userID = userID; self.tripID = tripID }
}
public struct PageRequest: Equatable, Sendable {
    public let offset: Int
    public let limit: Int
    public init(offset: Int = 0, limit: Int = 100) throws {
        guard offset >= 0, (1...500).contains(limit) else { throw ContractValidationError.invalidPageSize }
        self.offset = offset; self.limit = limit
    }
}

/// A harmless error vocabulary. Adapters must not embed raw HTTP/SQL/token details.
public enum RepositoryError: Error, Equatable, Sendable {
    case unauthenticated, accessDenied, revokedMembership, staleScope, invalidInput
    case unavailable, missingCapability, conflict, invalidResponse
}
public struct BackendCapabilities: Equatable, Sendable {
    public let membershipAndChat: Bool
    public let linkConstraints: Bool
    public let atomicPackingReplay: Bool
    public let atomicTripCreation: Bool
    public init(membershipAndChat: Bool, linkConstraints: Bool, atomicPackingReplay: Bool = false, atomicTripCreation: Bool = false) {
        self.membershipAndChat = membershipAndChat
        self.linkConstraints = linkConstraints
        self.atomicPackingReplay = atomicPackingReplay
        self.atomicTripCreation = atomicTripCreation
    }
    public var supportsNativeBaseline: Bool { membershipAndChat && linkConstraints }
}
public protocol CapabilityService: Sendable {
    /// A stage deployment/authorized capability check. Never silently fall back to old RPCs.
    func capabilities() async throws -> BackendCapabilities
}
public protocol TripService: Sendable {
    func trips(userID: UUID, page: PageRequest) async throws -> [Trip]
    func trip(in scope: TripScope) async throws -> Trip
    func seedDemo(userID: UUID) async throws -> UUID
}
public protocol PackingService: Sendable {
    func packingItems(in scope: TripScope, page: PageRequest) async throws -> [PackingItem]
    func addPackingItem(_ fields: PackingItemDraft, in scope: TripScope) async throws -> UUID
    func updatePackingItem(id: UUID, fields: PackingItemPatch, in scope: TripScope) async throws
    func removePackingItem(id: UUID, in scope: TripScope) async throws
}
public protocol PlanningService: Sendable {
    func stops(in scope: TripScope, page: PageRequest) async throws -> [TripStop]
    func activities(in scope: TripScope, page: PageRequest) async throws -> [Activity]
    func outfits(in scope: TripScope, page: PageRequest) async throws -> [Outfit]
    func themes(in scope: TripScope, page: PageRequest) async throws -> [Theme]
}
public protocol ProfileService: Sendable {
    /// Self only. Never use this to populate a group roster.
    func profile(userID: UUID) async throws -> Profile
}
public protocol ShipmentService: Sendable {
    func shipments(in scope: TripScope, page: PageRequest) async throws -> [Shipment]
}
public protocol NotificationService: Sendable {
    func notifications(userID: UUID, page: PageRequest) async throws -> [NotificationRow]
    func markRead(id: UUID, userID: UUID, readAt: DatabaseTimestamp) async throws
}

public struct ChatCursor: Equatable, Sendable {
    /// Postgres retains microseconds; pass the original timestamp, never a Date reconstruction.
    public let createdAt: DatabaseTimestamp
    public let id: UUID
    public init(createdAt: DatabaseTimestamp, id: UUID) throws {
        let s = createdAt.rawValue
        guard s.range(of: #"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{1,6})?(Z|\+00:00)$"#, options: .regularExpression) != nil
        else { throw ContractValidationError.invalidCursor }
        self.createdAt = createdAt; self.id = id
    }
}
public struct ChatPage: Equatable, Sendable {
    /// Newest first, ordered by (created_at DESC, id DESC).
    public let messages: [ChatMessage]
    public let nextCursor: ChatCursor?
    public init(messages: [ChatMessage], nextCursor: ChatCursor?) {
        self.messages = messages; self.nextCursor = nextCursor
    }
}
/// A bearer invitation is not an ordinary member field. Do not log/store in analytics.
public struct InviteCode: Equatable, Sendable, CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public let value: String
    public init(_ value: String) throws {
        guard !value.isEmpty, value.utf8.count <= 256,
              value.range(of: #"^[A-Za-z0-9_-]+$"#, options: .regularExpression) != nil
        else { throw ContractValidationError.invalidInviteCode }
        self.value = value
    }
    public var description: String { "<redacted invitation>" }
    public var debugDescription: String { description }
    /// `dump` and crash reporters read the mirror, not the description.
    public var customMirror: Mirror { Mirror(self, children: []) }
}
public struct ImportedLine: Codable, Equatable, Sendable {
    public let sender: String?
    public let body: String
    public init(sender: String?, body: String) { self.sender = sender; self.body = body }
    private enum CodingKeys: String, CodingKey { case sender = "author_name", body }
}
public protocol CollaborationService: Sendable {
    func members(in scope: TripScope, page: PageRequest) async throws -> [TripMember]
    func addMember(_ fields: MemberDraft, in scope: TripScope) async throws -> UUID
    func inviteCode(memberID: UUID, in scope: TripScope) async throws -> InviteCode
    func redeem(_ code: InviteCode, userID: UUID) async throws -> UUID
    func chat(in scope: TripScope, before: ChatCursor?, limit: Int) async throws -> ChatPage
    /// Server binds identity and timestamp. UI must never supply an author ID/name.
    func sendMessage(_ body: String, in scope: TripScope) async throws
    func importChat(_ lines: [ImportedLine], in scope: TripScope) async throws
    func photos(in scope: TripScope, page: PageRequest) async throws -> [Photo]
    func comments(in scope: TripScope, page: PageRequest) async throws -> [CommentRow]
    func votes(in scope: TripScope, page: PageRequest) async throws -> [Vote]
    func reactions(in scope: TripScope, page: PageRequest) async throws -> [Reaction]
    func feed(in scope: TripScope, page: PageRequest) async throws -> [FeedEntry]
}

public enum TripResource: String, Codable, CaseIterable, Sendable {
    case members = "trip_members", activities, packing = "packing_items", outfits, themes, votes
    case photos, comments, reactions, shipments, feed = "trip_feed", chat = "chat_messages"
}
public struct RealtimeInvalidation: Equatable, Sendable {
    public enum Change: Equatable, Sendable { case insert, update, delete, reconcile }
    public let scope: TripScope
    public let resource: TripResource
    public let change: Change
    /// DELETE may expose only the ID; do not expect the removed row's data.
    public let rowID: UUID?
    public init(scope: TripScope, resource: TripResource, change: Change, rowID: UUID? = nil) {
        self.scope = scope; self.resource = resource; self.change = change; self.rowID = rowID
    }
}
public protocol TripSyncService: Sendable {
    /// Reconnect invalidations require an authoritative fetch; never assume all deltas arrived.
    func invalidations(in scope: TripScope) async throws -> AsyncThrowingStream<RealtimeInvalidation, any Error>
}
public protocol WeatherService: Sendable {
    /// A nil forecast field means unavailable, not zero or sunny.
    func forecast(latitude: Double, longitude: Double, start: LocalDate, end: LocalDate, in scope: TripScope) async throws -> [WeatherDay]
}
public enum ShoppingResult: Equatable, Sendable { case unavailable, results([ProductResult]) }
public enum TrackingAvailability: Equatable, Sendable { case manual, configuredButNotLive }
public protocol ShoppingService: Sendable {
    func search(_ query: String, in scope: TripScope) async throws -> ShoppingResult
    func tracking(carrier: String, number: String, in scope: TripScope) async throws -> TrackingAvailability
}
public struct PhotoUpload: Sendable {
    public let bytes: Data
    public let mimeType: String
    public init(bytes: Data, mimeType: String) { self.bytes = bytes; self.mimeType = mimeType }
}
public protocol MediaService: Sendable {
    /// Data verifies membership, image bytes/type/size, and permitted object path.
    func uploadTripPhoto(_ photo: PhotoUpload, in scope: TripScope) async throws -> String
    func signedTripPhotoURL(path: String, in scope: TripScope) async throws -> URL
}

/// Future transactional creation seam. Do not advertise or bind until server-side
/// capability is deployed and tested. Use a persisted request UUID for retries.
public protocol AtomicTripCreationService: Sendable {
    func create(_ request: CreateTripRequest, userID: UUID) async throws -> UUID
}
