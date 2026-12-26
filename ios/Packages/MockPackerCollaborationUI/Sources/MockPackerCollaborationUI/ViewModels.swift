import Foundation
import Observation

// Screen state for issue #19. Models are @MainActor @Observable like the
// shell's AppModel (#20); services arrive as protocols so previews and
// tests run entirely on the in-memory mocks.

private func message(for error: Error) -> String {
    if let collaboration = error as? CollaborationError {
        return collaboration.userMessage
    }
    return "Something went wrong. Try again."
}

// MARK: - Five-step trip creation

@MainActor @Observable
public final class TripCreationModel {
    public var draft = TripDraft()
    public private(set) var step = 0
    public private(set) var isWorking = false
    public var errorMessage: String?
    public private(set) var created: CreatedTrip?

    private let trips: any TripCreating
    private let today: () -> Date

    public init(trips: any TripCreating, today: @escaping () -> Date = Date.init) {
        self.trips = trips
        self.today = today
    }

    public var stepTitle: String { TripDraft.stepTitles[step] }
    public var isLastStep: Bool { step == TripDraft.stepTitles.count - 1 }

    public func next() {
        errorMessage = draft.validationError(step: step, today: today())
        if errorMessage == nil {
            step = min(step + 1, TripDraft.stepTitles.count - 1)
        }
    }

    public func back() {
        errorMessage = nil
        step = max(step - 1, 0)
    }

    public func addTraveler() { draft.travelers.append(TravelerDraft()) }

    public func removeTravelers(at offsets: IndexSet) {
        for index in offsets.sorted(by: >) where draft.travelers.indices.contains(index) {
            draft.travelers.remove(at: index)
        }
    }

    public func toggleActivity(_ activity: ActivityDraft) {
        if let index = draft.activities.firstIndex(where: { $0.kind == activity.kind }) {
            draft.activities.remove(at: index)
        } else {
            draft.activities.append(activity)
        }
    }

    public func isActivitySelected(_ activity: ActivityDraft) -> Bool {
        draft.activities.contains(where: { $0.kind == activity.kind })
    }

    public func submit() async {
        guard !isWorking, created == nil else { return }
        // Re-validate the gated steps: Review must not submit a draft
        // that was edited back into an invalid state.
        for gated in [0, 1] {
            if let problem = draft.validationError(step: gated, today: today()) {
                step = gated
                errorMessage = problem
                return
            }
        }
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }
        var cleaned = draft
        cleaned.travelers = draft.travelers.filter {
            !$0.name.trimmingCharacters(in: .whitespaces).isEmpty
        }
        do {
            created = try await trips.createTrip(cleaned)
        } catch {
            errorMessage = message(for: error)
        }
    }
}

// MARK: - Pasted-chat import

@MainActor @Observable
public final class ChatImportModel {
    public enum Phase: Equatable {
        case paste
        case preview
        case created(CreatedTrip, ChatSeedResult)
    }

    public private(set) var phase: Phase = .paste
    public var rawText = ""
    /// The editable preview. Nothing here is presented as certain.
    public var draft = TripDraft()
    public private(set) var isWorking = false
    public var errorMessage: String?

    private let services: CollaborationServices
    private let today: () -> Date

    public init(services: CollaborationServices, today: @escaping () -> Date = Date.init) {
        self.services = services
        self.today = today
    }

    public var canParse: Bool {
        !rawText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var canCreate: Bool { createBlockedReason == nil }

    /// Why Create trip stays disabled. Nil when the preview may be saved.
    /// Dates are guesses the person is asked to check, so a missing date is
    /// never treated as today.
    public var createBlockedReason: String? {
        if draft.name.trimmingCharacters(in: .whitespaces).isEmpty {
            return "Give the trip a name."
        }
        if draft.city.trimmingCharacters(in: .whitespaces).isEmpty {
            return "Enter the destination city."
        }
        guard let start = draft.startDate, let end = draft.endDate else {
            return "Choose the departure and return dates."
        }
        if end < start {
            return "The return date must be after departure."
        }
        return nil
    }

    public func parseAndContinue() {
        let parsed = services.parser.parse(rawText, today: today())
        draft = TripDraft()
        draft.name = parsed.suggestedName
        draft.kind = .group
        draft.city = parsed.city
        draft.startDate = parsed.startDate
        draft.endDate = parsed.endDate
        draft.notes = "Created by importing a group chat."
        draft.travelers = parsed.travelers.map { TravelerDraft(name: $0) }
        draft.activities = parsed.detectedActivities
        errorMessage = nil
        phase = .preview
    }

    public func backToPaste() {
        errorMessage = nil
        phase = .paste
    }

    public func create() async {
        guard canCreate, !isWorking else { return }
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }
        let trip: CreatedTrip
        do {
            trip = try await services.trips.createTrip(draft)
        } catch {
            errorMessage = message(for: error)
            return
        }
        // The trip exists from here on. A seeding failure is reported
        // as a partial result, never as "creation failed".
        let allLines = services.parser.splitLines(rawText)
        let kept = Array(allLines.suffix(HeuristicChatImportParser.maxImportLines))
        do {
            try await services.trips.seedImportedChat(tripID: trip.id, lines: kept)
            phase = .created(
                trip,
                .seeded(lineCount: kept.count, truncatedToNewest: kept.count < allLines.count))
        } catch {
            phase = .created(trip, .failed(message: message(for: error)))
        }
    }
}

// MARK: - Invitations

@MainActor @Observable
public final class InviteModel {
    public var name = ""
    public var email = ""
    public var role: TripRole = .traveler
    public private(set) var invite: TripInvite?
    public private(set) var isWorking = false
    public var errorMessage: String?

    private let invites: any InviteServicing
    private let tripID: String
    public let linkBase: URL

    public init(
        invites: any InviteServicing, tripID: String,
        linkBase: URL = URL(string: "https://mockpacker.com")!
    ) {
        self.invites = invites
        self.tripID = tripID
        self.linkBase = linkBase
    }

    public var inviteURL: URL? { invite?.url(base: linkBase) }

    public func requestInvite() async {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        guard !trimmedName.isEmpty, !isWorking else { return }
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }
        do {
            invite = try await invites.inviteMember(
                tripID: tripID, name: trimmedName,
                email: email.trimmingCharacters(in: .whitespaces).isEmpty
                    ? nil : email.trimmingCharacters(in: .whitespaces),
                role: role)
        } catch {
            errorMessage = message(for: error)
        }
    }

    /// Fetch a fresh link for an existing open seat.
    public func requestInvite(for member: TripMember) async {
        guard !isWorking else { return }
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }
        do {
            invite = try await invites.inviteCode(tripID: tripID, memberID: member.id)
            name = member.name
        } catch {
            errorMessage = message(for: error)
        }
    }
}

@MainActor @Observable
public final class RedeemInviteModel {
    public enum Phase: Equatable {
        case enterCode
        /// Opened while signed out; the shell keeps the code in memory
        /// until sign-in, then this model redeems it. Never persisted.
        case waitingForSignIn
        case joined(CreatedTrip)
    }

    public var codeText = ""
    public private(set) var phase: Phase = .enterCode
    public private(set) var isWorking = false
    public var errorMessage: String?

    private let invites: any InviteServicing
    private var pendingCode: String?

    public init(invites: any InviteServicing) {
        self.invites = invites
    }

    /// A code arrived from a link. When signed out it waits in memory;
    /// the shell clears it on sign-out and never writes it to disk.
    public func receive(code: String, isSignedIn: Bool) {
        codeText = code
        if isSignedIn {
            phase = .enterCode
        } else {
            pendingCode = code
            phase = .waitingForSignIn
        }
    }

    public func signInCompleted() async {
        guard phase == .waitingForSignIn, let pendingCode else { return }
        self.pendingCode = nil
        codeText = pendingCode
        phase = .enterCode
        await redeem()
    }

    public func discardPending() {
        pendingCode = nil
        codeText = ""
        phase = .enterCode
    }

    public func redeem() async {
        let code = codeText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !code.isEmpty, !isWorking else { return }
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }
        do {
            phase = .joined(try await invites.redeemInvite(code: code))
            codeText = ""
        } catch {
            errorMessage = message(for: error)
        }
    }
}

// MARK: - Group members

@MainActor @Observable
public final class GroupModel {
    public private(set) var members: [TripMember] = []
    public private(set) var isLoading = false
    public var errorMessage: String?
    /// The signed-in member's role, as the app composition reports it.
    public let myRole: TripRole

    private let group: any GroupServicing
    private let tripID: String

    public init(group: any GroupServicing, tripID: String, myRole: TripRole) {
        self.group = group
        self.tripID = tripID
        self.myRole = myRole
    }

    public var canOrganize: Bool { myRole.canOrganize }
    public var joinedCount: Int { members.filter(\.joined).count }

    public func load() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            members = try await group.members(tripID: tripID)
            errorMessage = nil
        } catch {
            errorMessage = message(for: error)
        }
    }

    public func changeRole(of member: TripMember, to role: TripRole) async {
        // The UI hides these controls from non-organizers and for the
        // owner; the model refuses anyway, and the server is the
        // final word.
        guard canOrganize, member.role != .owner, role != .owner else { return }
        do {
            try await group.updateRole(tripID: tripID, memberID: member.id, role: role)
            await load()
        } catch {
            errorMessage = message(for: error)
        }
    }

    public func remove(_ member: TripMember) async {
        guard canOrganize, member.role != .owner else { return }
        do {
            try await group.removeMember(tripID: tripID, memberID: member.id)
            await load()
        } catch {
            errorMessage = message(for: error)
        }
    }
}

// MARK: - Group chat

@MainActor @Observable
public final class ChatModel {
    /// Oldest first for display; paging loads backwards from the newest.
    public private(set) var messages: [ChatMessage] = []
    public private(set) var isLoading = false
    public private(set) var isLoadingEarlier = false
    public private(set) var isSending = false
    public private(set) var hasEarlier = false
    public var draft = ""
    public var errorMessage: String?
    public let myRole: TripRole
    public let currentUserID: String?

    private let chat: any ChatServicing
    private let tripID: String
    private var nextCursor: ChatCursor?
    public let pageSize: Int

    public init(
        chat: any ChatServicing, tripID: String, myRole: TripRole,
        currentUserID: String?, pageSize: Int = 50
    ) {
        self.chat = chat
        self.tripID = tripID
        self.myRole = myRole
        self.currentUserID = currentUserID
        self.pageSize = pageSize
    }

    public var canPost: Bool { myRole.canContribute }

    public func isMine(_ message: ChatMessage) -> Bool {
        message.origin == .authenticated
            && message.authorID != nil
            && message.authorID == currentUserID
    }

    /// Initial load and foreground sync share this path: fetch from the
    /// newest page backwards until overlapping loaded history (or history
    /// ends), preserving the existing oldest cursor so returning to the app
    /// never leaves an unfetchable gap.
    public func refresh() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            if messages.isEmpty {
                let page = try await chat.page(tripID: tripID, before: nil, limit: pageSize)
                messages = page.messages.reversed()
                nextCursor = page.nextCursor
                hasEarlier = page.nextCursor != nil
            } else {
                let knownIDs = Set(messages.map(\.id))
                let oldestLoaded = messages.first
                var cursor: ChatCursor?
                var incoming: [ChatMessage] = []
                let maxCatchUpPages = 20

                for _ in 0..<maxCatchUpPages {
                    let page = try await chat.page(tripID: tripID, before: cursor, limit: pageSize)
                    incoming.append(contentsOf: page.messages)
                    if page.messages.isEmpty { break }
                    if page.messages.contains(where: { knownIDs.contains($0.id) }) { break }
                    if let oldestLoaded, let oldestInPage = page.messages.last,
                       (oldestInPage.createdAt, oldestInPage.id) <= (oldestLoaded.createdAt, oldestLoaded.id) {
                        break
                    }
                    guard let next = page.nextCursor else { break }
                    cursor = next
                }
                merge(incoming)
            }
            errorMessage = nil
        } catch {
            errorMessage = message(for: error)
        }
    }

    public func loadEarlier() async {
        guard hasEarlier, !isLoadingEarlier, let cursor = nextCursor else { return }
        isLoadingEarlier = true
        defer { isLoadingEarlier = false }
        do {
            let page = try await chat.page(tripID: tripID, before: cursor, limit: pageSize)
            merge(page.messages)
            nextCursor = page.nextCursor
            hasEarlier = page.nextCursor != nil
            errorMessage = nil
        } catch {
            errorMessage = message(for: error)
        }
    }

    public func send() async {
        guard !isSending else { return }
        let originalDraft = draft
        let body = originalDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else { return }
        guard canPost else {
            errorMessage = CollaborationError.viewerCannotPost.userMessage
            return
        }
        isSending = true
        defer { isSending = false }
        do {
            let sent = try await chat.send(tripID: tripID, body: body)
            merge([sent])
            if draft == originalDraft {
                draft = ""
            }
            errorMessage = nil
        } catch {
            errorMessage = message(for: error)
        }
    }

    /// Dedupe by id, keep chronological order. Imported and system
    /// rows merge the same way; their origin rides along for display.
    private func merge(_ incoming: [ChatMessage]) {
        var byID = Dictionary(uniqueKeysWithValues: messages.map { ($0.id, $0) })
        for message in incoming {
            byID[message.id] = message
        }
        messages = byID.values.sorted {
            ($0.createdAt, $0.id) < ($1.createdAt, $1.id)
        }
    }
}
