import Foundation

// Provisional value types for issue #19, mirroring the web row types in
// packages/core/src/types.ts and supabase/migrations/001 + 004 + 006.
// When MockPackerContracts (#14) lands, these move there and this package
// imports them instead of defining its own. Nothing here talks to a
// backend: services are injected as protocols (see Services.swift).

/// Mirrors `TripRole` in packages/core/src/types.ts.
public enum TripRole: String, CaseIterable, Codable, Sendable {
    case owner
    case organizer
    case traveler
    case viewer

    public var label: String {
        switch self {
        case .owner: "Owner"
        case .organizer: "Organizer"
        case .traveler: "Traveler"
        case .viewer: "Viewer"
        }
    }

    public var blurb: String {
        switch self {
        case .owner: "Created the trip and can do everything."
        case .organizer: "Can invite people and organize the trip."
        case .traveler: "Can pack, chat, and add to the trip."
        case .viewer: "Can look, but can't change anything."
        }
    }

    /// Roles an organizer may hand out. The database rejects a second
    /// owner (migration 006), so `.owner` is never offered for invites.
    public static var invitable: [TripRole] { [.organizer, .traveler, .viewer] }

    public var canOrganize: Bool { self == .owner || self == .organizer }
    public var canContribute: Bool { self != .viewer }
}

/// Mirrors `TripKind` in packages/core/src/types.ts.
public enum TripKind: String, CaseIterable, Codable, Sendable {
    case personal
    case family
    case business
    case romantic
    case group
    case event

    public var label: String { rawValue.capitalized }
}

public struct TripMember: Identifiable, Equatable, Sendable {
    public var id: String
    public var name: String
    public var email: String?
    public var role: TripRole
    /// True once the invited person has redeemed their link and joined.
    public var joined: Bool
    /// The signed-in account this seat belongs to, once joined.
    public var userID: String?

    public init(
        id: String, name: String, email: String? = nil,
        role: TripRole, joined: Bool, userID: String? = nil
    ) {
        self.id = id
        self.name = name
        self.email = email
        self.role = role
        self.joined = joined
        self.userID = userID
    }

    public var statusLabel: String {
        if role == .owner { return role.label }
        return joined ? role.label : "\(role.label) · invited, not joined yet"
    }
}

/// An invitation code works like a password until it is used, so printing
/// or logging one never shows its value. Codes the database creates are
/// lowercase hex, 18 or 32 characters (see the shell's DeepLink, #20).
public struct InviteCode: Hashable, Sendable, CustomStringConvertible,
    CustomDebugStringConvertible, CustomReflectable
{
    public let value: String

    public init?(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count == 18 || trimmed.count == 32,
              trimmed.allSatisfy({ $0.isHexDigit && !$0.isUppercase })
        else { return nil }
        value = trimmed
    }

    public var description: String { "InviteCode(hidden)" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: []) }
}

public struct TripInvite: Equatable, Sendable {
    public var memberID: String
    public var memberName: String
    public var code: InviteCode
    /// Invite links expire 14 days after they are issued (migration 006);
    /// asking again after expiry issues a fresh code.
    public var expiresAt: Date?

    public init(memberID: String, memberName: String, code: InviteCode, expiresAt: Date? = nil) {
        self.memberID = memberID
        self.memberName = memberName
        self.code = code
        self.expiresAt = expiresAt
    }

    public func url(base: URL) -> URL {
        base.appendingPathComponent("join").appendingPathComponent(code.value)
    }
}

public enum ChatMessageOrigin: Equatable, Sendable {
    /// Posted by a signed-in member.
    case authenticated
    /// Seeded from a pasted group chat at import time. The author name is
    /// whatever the pasted text said; no account stands behind it.
    case imported
    /// Auto-posted milestone, e.g. "Trip created by importing a group chat".
    case system
}

public struct ChatMessage: Identifiable, Equatable, Sendable {
    public var id: String
    public var authorID: String?
    public var authorName: String
    public var body: String
    public var origin: ChatMessageOrigin
    public var createdAt: Date

    public init(
        id: String, authorID: String?, authorName: String, body: String,
        origin: ChatMessageOrigin, createdAt: Date
    ) {
        self.id = id
        self.authorID = authorID
        self.authorName = authorName
        self.body = body
        self.origin = origin
        self.createdAt = createdAt
    }

    /// How a stored row maps to an origin: system rows are `kind = 'system'`,
    /// imported rows have no author account (migration 006), everything
    /// else was posted by a signed-in member.
    public static func origin(kind: String, authorID: String?) -> ChatMessageOrigin {
        if kind == "system" { return .system }
        return authorID == nil ? .imported : .authenticated
    }
}

/// Cursor for latest-first chat paging: the oldest message already loaded.
public struct ChatCursor: Equatable, Sendable {
    public var createdAt: Date
    public var messageID: String

    public init(createdAt: Date, messageID: String) {
        self.createdAt = createdAt
        self.messageID = messageID
    }

    public init(message: ChatMessage) {
        self.init(createdAt: message.createdAt, messageID: message.id)
    }
}

public struct ChatPage: Equatable, Sendable {
    /// Newest first, as the service returns them.
    public var messages: [ChatMessage]
    /// Nil when there is nothing older to load.
    public var nextCursor: ChatCursor?

    public init(messages: [ChatMessage], nextCursor: ChatCursor?) {
        self.messages = messages
        self.nextCursor = nextCursor
    }
}

// MARK: - Trip creation draft

public struct TravelerDraft: Identifiable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var email: String
    public var role: TripRole

    public init(id: UUID = UUID(), name: String = "", email: String = "", role: TripRole = .traveler) {
        self.id = id
        self.name = name
        self.email = email
        self.role = role
    }
}

public struct ActivityDraft: Identifiable, Equatable, Sendable {
    public var id: String { kind }
    public var label: String
    public var kind: String

    public init(label: String, kind: String) {
        self.label = label
        self.kind = kind
    }
}

/// The five-step creation form, field for field with the web NewTripPage.
public struct TripDraft: Equatable, Sendable {
    // Step 1 — Basics
    public var name = ""
    public var kind: TripKind = .personal
    public var departLocation = ""
    public var startDate: Date?
    public var endDate: Date?
    public var transport = "flight"
    public var lodgingType = "hotel"
    public var laundryAvailable = false
    // Step 2 — Destination
    public var city = ""
    public var region = ""
    public var country = "United States"
    public var latitude: Double?
    public var longitude: Double?
    public var lodgingName = ""
    public var address = ""
    public var notes = ""
    // Step 3 — Travelers
    public var travelers: [TravelerDraft] = []
    // Step 4 — Activities
    public var activities: [ActivityDraft] = []

    public init() {}

    public static let stepTitles = ["Basics", "Destination", "Travelers", "Activities", "Review"]

    /// Same rules, in the same order, as the web form's validateStep.
    /// Returns the first problem, or nil when the step may advance.
    public func validationError(step: Int, today: Date, calendar: Calendar = .current) -> String? {
        switch step {
        case 0:
            if name.trimmingCharacters(in: .whitespaces).isEmpty {
                return "Give the trip a name."
            }
            guard let startDate, let endDate else {
                return "Choose the departure and return dates."
            }
            if calendar.startOfDay(for: endDate) < calendar.startOfDay(for: startDate) {
                return "The return date must be after departure."
            }
            if calendar.startOfDay(for: startDate) < calendar.startOfDay(for: today) {
                return "The departure date is in the past."
            }
            return nil
        case 1:
            if city.trimmingCharacters(in: .whitespaces).isEmpty {
                return "Enter the destination city."
            }
            return nil
        default:
            return nil
        }
    }
}

public struct CreatedTrip: Equatable, Sendable {
    public var id: String
    public var name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

/// What happened when an imported chat was seeded into the new trip.
/// The trip can exist even when seeding failed; the UI must say so
/// instead of pretending the import either fully worked or fully failed.
public enum ChatSeedResult: Equatable, Sendable {
    case seeded(lineCount: Int, truncatedToNewest: Bool)
    case failed(message: String)
    case notAttempted
}

// MARK: - Errors

/// Failures the collaboration screens know how to present. The live
/// adapter (MockPackerData, #22) maps server errors onto these; wording
/// for expired/used invites matches migration 006's messages.
public enum CollaborationError: Error, Equatable, Sendable {
    case inviteExpired
    case inviteAlreadyUsed
    case inviteNotRecognized
    case notOrganizer
    case notSignedIn
    case viewerCannotPost
    case offline
    case server(message: String)

    public var userMessage: String {
        switch self {
        case .inviteExpired:
            "That invitation has expired — ask the organizer for a new one."
        case .inviteAlreadyUsed:
            "That invitation was already used by someone else."
        case .inviteNotRecognized:
            "That code did not work. Check it and try again."
        case .notOrganizer:
            "Only organizers can get an invitation link."
        case .notSignedIn:
            "Sign in first, then open the invitation again."
        case .viewerCannotPost:
            "Viewers can read the chat but can't post."
        case .offline:
            "You're offline. Check your connection and try again."
        case .server(let message):
            message
        }
    }
}
