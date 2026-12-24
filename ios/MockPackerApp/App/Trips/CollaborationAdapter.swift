import Foundation
import MockPackerCollaborationUI
import MockPackerContracts
import MockPackerData
import MockPackerShell
import MockPackerTripUI

/// Connects the trip creation, invitation, group and chat screens to the trip services.
actor CollaborationAdapter: TripCreating, InviteServicing, GroupServicing, ChatServicing {
    private let user: SignedInUser
    private let backend: TripBackend
    /// Called after a trip was created or joined, with its ID.
    private let onNewTrip: @Sendable (UUID) async -> Void
    /// The screens page by `Date`, which drops the microseconds the server sorts by,
    /// so the exact time of each message is kept here.
    private var exactTimes: [String: DatabaseTimestamp] = [:]
    /// Trying the same form again reuses its request ID, so it can't make a second trip.
    private var unfinished: NewTripPlan?

    init(user: SignedInUser, backend: TripBackend, onNewTrip: @escaping @Sendable (UUID) async -> Void) {
        self.user = user
        self.backend = backend
        self.onNewTrip = onNewTrip
    }

    nonisolated var services: CollaborationServices {
        CollaborationServices(trips: self, parser: CoreChatParser(), invites: self, group: self, chat: self)
    }

    // MARK: Creating trips

    func createTrip(_ draft: MockPackerCollaborationUI.TripDraft) async throws -> CreatedTrip {
        try await rewording {
            guard let creation = backend.creation else { throw RepositoryError.missingCapability }
            let plan = try unfinished.flatMap { $0.form == draft ? $0 : nil } ?? NewTripPlan(draft)
            unfinished = plan
            let id = try await creation.create(plan.request, userID: user.id)
            let services = try await backend.services(id)
            let scope = TripScope(userID: user.id, tripID: id)
            let members = try await allPages { try await services.members(in: scope, page: $0) }
            let activities = try await allPages { try await services.activities(in: scope, page: $0) }
            // After a failure partway, trying again continues where it stopped.
            let saved = try await allPages { try await services.packingItems(in: scope, page: $0) }
            for item in plan.packingList(members: members, activities: activities).dropFirst(saved.count) {
                _ = try await services.addPackingItem(item, in: scope)
            }
            unfinished = nil
            await onNewTrip(id)
            return CreatedTrip(id: id.uuidString, name: plan.request.trip.name)
        }
    }

    func seedImportedChat(tripID: String, lines: [ImportedChatLine]) async throws {
        try await inTrip(tripID) { services, scope in
            try await services.importChat(lines.map { ImportedLine(sender: $0.authorName, body: $0.body) }, in: scope)
        }
    }

    // MARK: Invitations

    func inviteMember(
        tripID: String, name: String, email: String?, role: MockPackerCollaborationUI.TripRole
    ) async throws -> TripInvite {
        try await inTrip(tripID) { services, scope in
            let draft = MemberDraft(name: name, email: email, role: .init(role), color: "#0e7490")
            let member = try await services.addMember(draft, in: scope)
            return try await invite(member, name: name, services, scope)
        }
    }

    func inviteCode(tripID: String, memberID: String) async throws -> TripInvite {
        try await inTrip(tripID) { services, scope in
            let id = try UUID(screenID: memberID)
            let member = try await allPages { try await services.members(in: scope, page: $0) }.first { $0.id == id }
            guard let member else { throw RepositoryError.conflict }
            return try await invite(id, name: member.name, services, scope)
        }
    }

    private func invite(_ member: UUID, name: String, _ services: any TripServices, _ scope: TripScope) async throws -> TripInvite {
        let code = try await services.inviteCode(memberID: member, in: scope)
        guard let shown = MockPackerCollaborationUI.InviteCode(code.value) else { throw RepositoryError.invalidResponse }
        return TripInvite(memberID: member.uuidString, memberName: name, code: shown)
    }

    func redeemInvite(code: String) async throws -> CreatedTrip {
        try await rewording {
            let trip = try await backend.redeem(typed: code, userID: user.id)
            await onNewTrip(trip.id)
            return CreatedTrip(id: trip.id.uuidString, name: trip.name)
        }
    }

    // MARK: Group

    func members(tripID: String) async throws -> [MockPackerCollaborationUI.TripMember] {
        try await inTrip(tripID) { services, scope in
            try await allPages { try await services.members(in: scope, page: $0) }.map {
                .init(id: $0.id.uuidString, name: $0.name, email: $0.email, role: .init($0.role), joined: $0.joined,
                      userID: $0.userID?.uuidString)
            }
        }
    }

    // Contracts has no way to change or remove a member yet.
    func updateRole(tripID: String, memberID: String, role: MockPackerCollaborationUI.TripRole) async throws {
        throw CollaborationError(RepositoryError.missingCapability)
    }

    func removeMember(tripID: String, memberID: String) async throws {
        throw CollaborationError(RepositoryError.missingCapability)
    }

    // MARK: Chat

    func page(
        tripID: String, before cursor: MockPackerCollaborationUI.ChatCursor?, limit: Int
    ) async throws -> MockPackerCollaborationUI.ChatPage {
        try await inTrip(tripID) { services, scope in
            var before: MockPackerContracts.ChatCursor?
            if let cursor {
                guard let time = exactTimes[cursor.messageID] else { throw RepositoryError.invalidInput }
                before = try .init(createdAt: time, id: UUID(screenID: cursor.messageID))
            }
            let page = try await services.chat(in: scope, before: before, limit: limit)
            let messages = page.messages.map(show)
            return .init(messages: messages, nextCursor: page.nextCursor == nil ? nil : messages.last.map { .init(message: $0) })
        }
    }

    func send(tripID: String, body: String) async throws -> MockPackerCollaborationUI.ChatMessage {
        try await inTrip(tripID) { services, scope in
            try await services.sendMessage(body, in: scope)
            // Sending returns nothing, so read back the message the server stored.
            let newest = try await services.chat(in: scope, before: nil, limit: 20).messages
            guard let sent = newest.first(where: { $0.authorID == user.id && $0.body == body }) else { throw RepositoryError.invalidResponse }
            return show(sent)
        }
    }

    private func show(_ message: MockPackerContracts.ChatMessage) -> MockPackerCollaborationUI.ChatMessage {
        let id = message.id.uuidString
        exactTimes[id] = message.createdAt
        let author = message.authorID?.uuidString
        return .init(id: id, authorID: author, authorName: message.authorName, body: message.body,
                     origin: MockPackerCollaborationUI.ChatMessage.origin(kind: message.kind.rawValue, authorID: author),
                     createdAt: message.createdAt.date ?? .distantPast)
    }

    // MARK: Helpers

    private func inTrip<T>(_ tripID: String, _ work: (any TripServices, TripScope) async throws -> T) async throws -> T {
        do {
            let id = try UUID(screenID: tripID)
            return try await work(backend.services(id), TripScope(userID: user.id, tripID: id))
        } catch {
            throw CollaborationError.shown(for: error)
        }
    }

    private func rewording<T>(_ work: () async throws -> T) async throws -> T {
        do {
            return try await work()
        } catch {
            throw CollaborationError.shown(for: error)
        }
    }
}

private extension CollaborationError {
    /// The wording for an error. Cancelling isn't one, so it passes through.
    static func shown(for error: any Error) -> any Error {
        error is CancellationError ? error : CollaborationError(error)
    }

    init(_ error: any Error) {
        self = switch error {
        case let known as CollaborationError: known
        case RepositoryError.unauthenticated: .notSignedIn
        case InvitationFailure.expired: .inviteExpired
        case InvitationFailure.used: .inviteAlreadyUsed
        case InvitationFailure.invalid: .inviteNotRecognized
        default: .server(message: TripDataError(error).message)
        }
    }
}

private extension MockPackerCollaborationUI.TripRole {
    /// An unknown role gets the fewest rights.
    init(_ role: MockPackerContracts.TripRole) { self = Self(rawValue: role.rawValue) ?? .viewer }
}

extension MockPackerContracts.TripRole {
    init(_ role: MockPackerCollaborationUI.TripRole) { self = Self(rawValue: role.rawValue) ?? .viewer }
}
