import Foundation

// Service protocols the collaboration screens consume. Screens never
// create services and never talk to Supabase directly; the app target
// injects implementations (live ones from MockPackerData, #22; the
// in-memory ones in MockServices.swift for previews and tests).
// These protocols are the provisional contract surface for #19 and move
// to MockPackerContracts when #14 lands.

public protocol TripCreating: Sendable {
    func createTrip(_ draft: TripDraft) async throws -> CreatedTrip
    /// Seed a brand-new trip's chat with imported lines. Only the trip
    /// owner may do this, and only into a trip with no chat yet
    /// (migration 006's import_trip_chat).
    func seedImportedChat(tripID: String, lines: [ImportedChatLine]) async throws
}

public struct ImportedChatLine: Equatable, Sendable {
    public var authorName: String
    public var body: String

    public init(authorName: String, body: String) {
        self.authorName = authorName
        self.body = body
    }
}

/// Best-guess trip skeleton from pasted chat text. Deterministic
/// heuristics only, so the result is always shown as editable fields,
/// never presented as certain.
public struct ParsedChatImport: Equatable, Sendable {
    public var suggestedName: String
    public var city: String
    public var startDate: Date?
    public var endDate: Date?
    public var travelers: [String]
    public var detectedActivities: [ActivityDraft]

    public init(
        suggestedName: String, city: String, startDate: Date?, endDate: Date?,
        travelers: [String], detectedActivities: [ActivityDraft]
    ) {
        self.suggestedName = suggestedName
        self.city = city
        self.startDate = startDate
        self.endDate = endDate
        self.travelers = travelers
        self.detectedActivities = detectedActivities
    }
}

public protocol ChatImportParsing: Sendable {
    func parse(_ raw: String, today: Date) -> ParsedChatImport
    func splitLines(_ raw: String) -> [ImportedChatLine]
}

public protocol InviteServicing: Sendable {
    /// Add a traveler seat and return its invitation. Organizers only;
    /// the server enforces this, the UI merely hides the affordance.
    func inviteMember(tripID: String, name: String, email: String?, role: TripRole) async throws -> TripInvite
    /// Fetch the code for an existing open seat, one at a time.
    /// Organizers only (migration 006's trip_invite_code).
    func inviteCode(tripID: String, memberID: String) async throws -> TripInvite
    /// Join the trip the code belongs to. Throws CollaborationError
    /// .inviteExpired / .inviteAlreadyUsed / .inviteNotRecognized.
    func redeemInvite(code: String) async throws -> CreatedTrip
}

public protocol GroupServicing: Sendable {
    func members(tripID: String) async throws -> [TripMember]
    func updateRole(tripID: String, memberID: String, role: TripRole) async throws
    func removeMember(tripID: String, memberID: String) async throws
}

public protocol ChatServicing: Sendable {
    /// One page, newest first. Pass the previous page's nextCursor to
    /// page backwards; nil starts from the newest message.
    func page(tripID: String, before cursor: ChatCursor?, limit: Int) async throws -> ChatPage
    func send(tripID: String, body: String) async throws -> ChatMessage
}

/// Everything the Group tab needs, injected as one value so the app
/// target wires it in a single place.
public struct CollaborationServices: Sendable {
    public var trips: any TripCreating
    public var parser: any ChatImportParsing
    public var invites: any InviteServicing
    public var group: any GroupServicing
    public var chat: any ChatServicing

    public init(
        trips: any TripCreating,
        parser: any ChatImportParsing,
        invites: any InviteServicing,
        group: any GroupServicing,
        chat: any ChatServicing
    ) {
        self.trips = trips
        self.parser = parser
        self.invites = invites
        self.group = group
        self.chat = chat
    }
}
