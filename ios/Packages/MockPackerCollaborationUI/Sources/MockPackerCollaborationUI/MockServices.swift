import Foundation

// In-memory services for previews, tests, and the app's preview
// environment. All people and trips here are fictional fixtures; no
// real account, chat, or invitation is ever represented. The live
// implementations belong to MockPackerData (#22).

public final class MockCollaborationServices: TripCreating, InviteServicing,
    GroupServicing, ChatServicing, @unchecked Sendable
{
    private let lock = NSLock()
    private var memberRows: [TripMember]
    private var chatRows: [ChatMessage]
    private var inviteStates: [String: InviteState] = [:]
    private var counter = 0

    /// When set, the next call to any service throws it, once.
    public var nextError: CollaborationError?
    /// When set, seeding an imported chat throws it (the trip still
    /// gets created, exercising the partial-result path).
    public var seedError: CollaborationError?
    public private(set) var createdDrafts: [TripDraft] = []
    public private(set) var seededLines: [ImportedChatLine] = []

    private enum InviteState {
        case open(memberID: String, memberName: String)
        case expired
        case used
    }

    public init(members: [TripMember] = MockCollaborationServices.fixtureMembers,
                messages: [ChatMessage] = MockCollaborationServices.fixtureMessages) {
        memberRows = members
        chatRows = messages
        // Fictional fixture codes, in the database's hex format.
        inviteStates["0123456789abcdef01"] = .open(memberID: "member-priya", memberName: "Priya")
        inviteStates["0123456789abcdef02"] = .expired
        inviteStates["0123456789abcdef03"] = .used
    }

    public var services: CollaborationServices {
        CollaborationServices(
            trips: self, parser: HeuristicChatImportParser(),
            invites: self, group: self, chat: self)
    }

    private func consumeError() throws {
        lock.lock()
        defer { lock.unlock() }
        if let nextError {
            self.nextError = nil
            throw nextError
        }
    }

    private func nextID(_ prefix: String) -> String {
        lock.lock()
        defer { lock.unlock() }
        counter += 1
        return "\(prefix)-\(counter)"
    }

    private func freshCode() -> InviteCode {
        lock.lock()
        defer { lock.unlock() }
        counter += 1
        let hex = String(format: "%018x", counter + 0xABC)
        return InviteCode(hex)!
    }

    // MARK: TripCreating

    public func createTrip(_ draft: TripDraft) async throws -> CreatedTrip {
        try consumeError()
        lock.lock()
        createdDrafts.append(draft)
        lock.unlock()
        return CreatedTrip(id: nextID("trip"), name: draft.name)
    }

    public func seedImportedChat(tripID: String, lines: [ImportedChatLine]) async throws {
        if let seedError { throw seedError }
        try consumeError()
        lock.lock()
        seededLines = lines
        lock.unlock()
    }

    // MARK: InviteServicing

    public func inviteMember(
        tripID: String, name: String, email: String?, role: TripRole
    ) async throws -> TripInvite {
        try consumeError()
        guard role != .owner else {
            throw CollaborationError.server(
                message: "A trip has one owner. Invite this traveler with another role.")
        }
        let member = TripMember(
            id: nextID("member"), name: name, email: email, role: role, joined: false)
        let code = freshCode()
        lock.lock()
        memberRows.append(member)
        inviteStates[code.value] = .open(memberID: member.id, memberName: name)
        lock.unlock()
        return TripInvite(
            memberID: member.id, memberName: name, code: code,
            expiresAt: Date().addingTimeInterval(14 * 24 * 60 * 60))
    }

    public func inviteCode(tripID: String, memberID: String) async throws -> TripInvite {
        try consumeError()
        lock.lock()
        let member = memberRows.first(where: { $0.id == memberID })
        lock.unlock()
        guard let member else {
            throw CollaborationError.server(message: "That traveler is no longer on the trip.")
        }
        let code = freshCode()
        lock.lock()
        inviteStates[code.value] = .open(memberID: member.id, memberName: member.name)
        lock.unlock()
        return TripInvite(
            memberID: member.id, memberName: member.name, code: code,
            expiresAt: Date().addingTimeInterval(14 * 24 * 60 * 60))
    }

    public func redeemInvite(code: String) async throws -> CreatedTrip {
        try consumeError()
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        lock.lock()
        let state = inviteStates[trimmed]
        if case .some(.open(_, _)) = state {
            inviteStates[trimmed] = .used
        }
        lock.unlock()
        switch state {
        case .some(.open(_, _)):
            return CreatedTrip(id: "trip-lisbon", name: "Lisbon Getaway")
        case .some(.expired):
            throw CollaborationError.inviteExpired
        case .some(.used):
            throw CollaborationError.inviteAlreadyUsed
        case nil:
            throw CollaborationError.inviteNotRecognized
        }
    }

    // MARK: GroupServicing

    public func members(tripID: String) async throws -> [TripMember] {
        try consumeError()
        lock.lock()
        defer { lock.unlock() }
        return memberRows
    }

    public func updateRole(tripID: String, memberID: String, role: TripRole) async throws {
        try consumeError()
        lock.lock()
        defer { lock.unlock() }
        if let index = memberRows.firstIndex(where: { $0.id == memberID }) {
            memberRows[index].role = role
        }
    }

    public func removeMember(tripID: String, memberID: String) async throws {
        try consumeError()
        lock.lock()
        defer { lock.unlock() }
        memberRows.removeAll(where: { $0.id == memberID })
    }

    // MARK: ChatServicing

    public func page(tripID: String, before cursor: ChatCursor?, limit: Int) async throws -> ChatPage {
        try consumeError()
        lock.lock()
        let all = chatRows.sorted { ($0.createdAt, $0.id) > ($1.createdAt, $1.id) }
        lock.unlock()
        let older: [ChatMessage]
        if let cursor {
            older = all.filter {
                ($0.createdAt, $0.id) < (cursor.createdAt, cursor.messageID)
            }
        } else {
            older = all
        }
        let slice = Array(older.prefix(limit))
        let next = older.count > slice.count ? slice.last.map(ChatCursor.init(message:)) : nil
        return ChatPage(messages: slice, nextCursor: next)
    }

    public func send(tripID: String, body: String) async throws -> ChatMessage {
        try consumeError()
        let message = ChatMessage(
            id: nextID("message"), authorID: "user-maya", authorName: "Maya",
            body: body, origin: .authenticated, createdAt: Date())
        lock.lock()
        chatRows.append(message)
        lock.unlock()
        return message
    }

    /// Test/preview helper: a message arrives from someone else.
    public func receive(_ message: ChatMessage) {
        lock.lock()
        chatRows.append(message)
        lock.unlock()
    }

    // MARK: Fixtures (fictional)

    public static var fixtureMembers: [TripMember] {
        [
            TripMember(id: "member-maya", name: "Maya", role: .owner,
                       joined: true, userID: "user-maya"),
            TripMember(id: "member-jon", name: "Jon", role: .traveler,
                       joined: true, userID: "user-jon"),
            TripMember(id: "member-priya", name: "Priya", role: .traveler,
                       joined: false),
            TripMember(id: "member-sam", name: "Sam", role: .viewer,
                       joined: true, userID: "user-sam"),
        ]
    }

    public static var fixtureMessages: [ChatMessage] {
        let base = Date(timeIntervalSince1970: 1_800_000_000)
        return [
            ChatMessage(id: "msg-1", authorID: nil, authorName: "Maya",
                        body: "ok so are we doing Lisbon Aug 14–20??",
                        origin: .imported, createdAt: base),
            ChatMessage(id: "msg-2", authorID: nil, authorName: "Jon",
                        body: "yes!! I already found a flight",
                        origin: .imported, createdAt: base.addingTimeInterval(60)),
            ChatMessage(id: "msg-3", authorID: nil, authorName: "",
                        body: "✨ Trip created by importing a group chat",
                        origin: .system, createdAt: base.addingTimeInterval(120)),
            ChatMessage(id: "msg-4", authorID: "user-jon", authorName: "Jon",
                        body: "Booked! Landing at noon.",
                        origin: .authenticated, createdAt: base.addingTimeInterval(3600)),
        ]
    }
}
