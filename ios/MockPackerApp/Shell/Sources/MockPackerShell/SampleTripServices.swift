import Foundation
import MockPackerContracts

/// Made-up trips for preview builds, kept in memory. It follows the same rules as the
/// server where the screens depend on them: viewers can't write, only organizers
/// invite, and an invitation works once.
public actor SampleTripServices: TripServices, AtomicTripCreationService {
    /// Opens the Lisbon trip. For trying out invitation links in preview builds.
    public static let inviteCode = "0123456789abcdef0123456789abcdef"

    private let user: SignedInUser
    private let now: @Sendable () -> Date
    private var trips: [Trip] = []
    private var members: [TripMember] = []
    private var activities: [Activity] = []
    private var items: [PackingItem] = []
    private var themes: [Theme] = []
    private var shipments: [Shipment] = []
    private var feed: [FeedEntry] = []
    private var messages: [ChatMessage] = []
    private var invites: [String: UUID] = [:]
    private var creationRequests: [UUID: UUID] = [:]

    public init(user: SignedInUser, now: @escaping @Sendable () -> Date = { Date() }) {
        self.user = user
        self.now = now
        let beach = UUID(), lisbon = UUID()
        let time = Self.timestamp(now())
        let day = { (offset: Int) in Self.day(offset, from: now()) }

        trips = [
            Trip(id: beach, ownerID: user.id, name: "Maui Beach Week", tripType: .group, city: "Kihei", region: "HI",
                 country: "United States", startDate: day(12), endDate: day(17), travelersCount: 3,
                 laundryAvailable: false, isDemo: false, createdAt: time),
            Trip(id: lisbon, ownerID: UUID(), name: "Lisbon Getaway", tripType: .group, city: "Lisbon", region: "",
                 country: "Portugal", startDate: day(60), endDate: day(66), travelersCount: 2,
                 laundryAvailable: true, isDemo: false, createdAt: time),
        ]
        let me = TripMember(id: UUID(), tripID: beach, userID: user.id, name: "You", role: .owner, color: "#0e7490", joined: true)
        let jon = TripMember(id: UUID(), tripID: beach, userID: UUID(), name: "Jon", role: .traveler, color: "#a16207", joined: true)
        let priya = TripMember(id: UUID(), tripID: beach, name: "Priya", role: .traveler, color: "#15803d", joined: false)
        let host = TripMember(id: UUID(), tripID: lisbon, userID: UUID(), name: "Maya", role: .owner, color: "#7c3aed", joined: true)
        let seat = TripMember(id: UUID(), tripID: lisbon, name: "You", role: .traveler, color: "#0e7490", joined: false)
        members = [me, jon, priya, host, seat]
        invites = [Self.inviteCode: seat.id]

        let dinner = Activity(id: UUID(), tripID: beach, name: "Formal dinner", kind: "formal_dinner", date: day(14),
                              dressCode: "formal", setting: "indoor", intensity: "low")
        activities = [
            Activity(id: UUID(), tripID: beach, name: "Beach day", kind: "beach", date: day(13), setting: "outdoor", intensity: "low"),
            dinner,
        ]
        themes = [Theme(id: UUID(), tripID: beach, name: "White linen night", date: day(14), status: .voting)]

        func item(_ name: String, _ category: String, for member: TripMember?, packed: Bool = false,
                  status: BagStatus = .own, activity: Activity? = nil, lastMinute: Bool = false) -> PackingItem {
            PackingItem(id: UUID(), tripID: beach, memberID: member?.id, name: name, category: category, qty: 1,
                        required: true, packed: packed, status: status, day: activity?.date, activityID: activity?.id,
                        lastMinute: lastMinute, createdAt: time)
        }
        let sandals = item("Sandals", "Shoes", for: jon, status: .ordered)
        items = [
            item("Boarding pass", "Travel documents", for: me, packed: true),
            item("Swimsuit", "Clothing", for: me),
            item("White linen outfit", "Clothing", for: me, status: .need, activity: dinner),
            item("Phone charger", "Chargers", for: me, lastMinute: true),
            item("ID card", "Travel documents", for: jon),
            sandals,
            item("Reef-safe sunscreen", "Toiletries", for: nil, packed: true),
        ]
        shipments = [Shipment(id: UUID(), tripID: beach, memberID: jon.id, packingItemID: sandals.id, carrier: "ups",
                              retailer: "Beach shop", status: .inTransit, etaDate: day(4), createdAt: time)]
        feed = [FeedEntry(id: UUID(), tripID: beach, actorName: "Jon", kind: "packed", message: "packed sunscreen", createdAt: time)]

        func message(_ minutesAgo: Double, _ author: TripMember?, _ name: String, _ body: String, _ kind: ChatKind = .message) -> ChatMessage {
            ChatMessage(id: UUID(), tripID: beach, authorID: author?.userID, authorName: name, body: body, kind: kind,
                        createdAt: Self.timestamp(now().addingTimeInterval(-60 * minutesAgo)))
        }
        messages = [
            message(90, nil, "Jon", "Beach week is happening!"),
            message(60, nil, "", "Trip created by importing a group chat", .system),
            message(30, jon, "Jon", "I booked the dinner."),
        ]
    }

    // MARK: Trips

    public func trips(userID: UUID, page: PageRequest) throws -> [Trip] {
        let mine = Set(members.filter { $0.userID == userID }.map(\.tripID))
        return slice(trips.filter { mine.contains($0.id) }.sorted { ($0.startDate, $0.name) < ($1.startDate, $1.name) }, page)
    }

    public func trip(in scope: TripScope) throws -> Trip {
        try check(scope)
        guard let trip = trips.first(where: { $0.id == scope.tripID }) else { throw RepositoryError.revokedMembership }
        return trip
    }

    public func seedDemo(userID: UUID) throws -> UUID { throw RepositoryError.missingCapability }

    /// Repeating a request returns the trip it already made.
    public func create(_ request: CreateTripRequest, userID: UUID) throws -> UUID {
        if let existing = creationRequests[request.requestID] { return existing }
        let draft = request.trip
        let id = UUID()
        trips.append(Trip(
            id: id, ownerID: userID, name: draft.name, tripType: draft.tripType, city: draft.city, region: draft.region,
            country: draft.country, lodgingType: draft.lodgingType, lodgingName: draft.lodgingName, address: draft.address,
            departLocation: draft.departLocation, transport: draft.transport, startDate: draft.startDate,
            endDate: draft.endDate, travelersCount: draft.travelersCount, laundryAvailable: draft.laundryAvailable,
            lat: draft.lat, lon: draft.lon, notes: draft.notes, isDemo: false, createdAt: Self.timestamp(now())
        ))
        members.append(TripMember(id: UUID(), tripID: id, userID: userID, name: "You", role: .owner, color: "#0e7490", joined: true))
        members += request.members.map { member(from: $0, trip: id) }
        activities += request.activities.map {
            Activity(id: UUID(), tripID: id, name: $0.name, kind: $0.kind, date: $0.date, startTime: $0.startTime,
                     endTime: $0.endTime, location: $0.location, dressCode: $0.dressCode, setting: $0.setting,
                     intensity: $0.intensity, equipment: $0.equipment, notes: $0.notes)
        }
        items += request.packingItems.map { item(from: $0, trip: id) }
        addImported(request.importedChat, trip: id)
        creationRequests[request.requestID] = id
        return id
    }

    // MARK: Packing

    public func packingItems(in scope: TripScope, page: PageRequest) throws -> [PackingItem] {
        try rows(items, \.tripID, scope, page)
    }

    public func addPackingItem(_ fields: PackingItemDraft, in scope: TripScope) throws -> UUID {
        try check(scope, writing: true)
        let new = item(from: fields, trip: scope.tripID)
        items.append(new)
        return new.id
    }

    public func updatePackingItem(id: UUID, fields: PackingItemPatch, in scope: TripScope) throws {
        try check(scope, writing: true)
        guard let index = items.firstIndex(where: { $0.id == id && $0.tripID == scope.tripID }) else { throw RepositoryError.conflict }
        let old = items[index]
        items[index] = PackingItem(
            id: old.id, tripID: old.tripID, memberID: fields.memberID.applied(to: old.memberID), name: fields.name ?? old.name,
            category: fields.category ?? old.category, qty: fields.qty ?? old.qty, required: fields.required ?? old.required,
            packed: fields.packed ?? old.packed, status: fields.status ?? old.status, day: fields.day.applied(to: old.day),
            activityID: fields.activityID.applied(to: old.activityID), lastMinute: fields.lastMinute ?? old.lastMinute,
            notes: fields.notes.applied(to: old.notes), photoPath: old.photoPath, externalImageUrl: old.externalImageUrl,
            productUrl: fields.productURL.applied(to: old.productUrl), store: fields.store.applied(to: old.store),
            estPrice: fields.estPrice.applied(to: old.estPrice), createdBy: old.createdBy, createdAt: old.createdAt
        )
    }

    public func removePackingItem(id: UUID, in scope: TripScope) throws {
        try check(scope, writing: true)
        items.removeAll { $0.id == id && $0.tripID == scope.tripID }
    }

    // MARK: Plans and shipments

    public func stops(in scope: TripScope, page: PageRequest) throws -> [TripStop] { try check(scope); return [] }
    public func activities(in scope: TripScope, page: PageRequest) throws -> [Activity] { try rows(activities, \.tripID, scope, page) }
    public func outfits(in scope: TripScope, page: PageRequest) throws -> [Outfit] { try check(scope); return [] }
    public func themes(in scope: TripScope, page: PageRequest) throws -> [Theme] { try rows(themes, \.tripID, scope, page) }
    public func shipments(in scope: TripScope, page: PageRequest) throws -> [Shipment] { try rows(shipments, \.tripID, scope, page) }

    // MARK: Group

    public func members(in scope: TripScope, page: PageRequest) throws -> [TripMember] { try rows(members, \.tripID, scope, page) }

    public func addMember(_ fields: MemberDraft, in scope: TripScope) throws -> UUID {
        try check(scope, organizing: true)
        guard fields.role != .owner else { throw RepositoryError.invalidInput }
        let new = member(from: fields, trip: scope.tripID)
        members.append(new)
        return new.id
    }

    public func inviteCode(memberID: UUID, in scope: TripScope) throws -> InviteCode {
        try check(scope, organizing: true)
        guard members.contains(where: { $0.id == memberID && $0.tripID == scope.tripID && !$0.joined }) else { throw RepositoryError.conflict }
        let code = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        invites = invites.filter { $0.value != memberID }
        invites[code] = memberID
        return try InviteCode(code)
    }

    public func redeem(_ code: InviteCode, userID: UUID) throws -> UUID {
        guard let seat = invites[code.value], let index = members.firstIndex(where: { $0.id == seat }) else { throw RepositoryError.invalidInput }
        let old = members[index]
        invites[code.value] = nil
        if members.contains(where: { $0.tripID == old.tripID && $0.userID == userID }) { return old.tripID }
        members[index] = TripMember(id: old.id, tripID: old.tripID, userID: userID, name: old.name, email: old.email,
                                    role: old.role, color: old.color, joined: true)
        return old.tripID
    }

    public func photos(in scope: TripScope, page: PageRequest) throws -> [Photo] { try check(scope); return [] }
    public func comments(in scope: TripScope, page: PageRequest) throws -> [CommentRow] { try check(scope); return [] }
    public func votes(in scope: TripScope, page: PageRequest) throws -> [Vote] { try check(scope); return [] }
    public func reactions(in scope: TripScope, page: PageRequest) throws -> [Reaction] { try check(scope); return [] }
    public func feed(in scope: TripScope, page: PageRequest) throws -> [FeedEntry] { try rows(feed, \.tripID, scope, page) }

    // MARK: Chat

    public func chat(in scope: TripScope, before: ChatCursor?, limit: Int) throws -> ChatPage {
        try check(scope)
        let key = { (message: ChatMessage) in (message.createdAt.rawValue, message.id.uuidString) }
        let older = messages
            .filter { $0.tripID == scope.tripID }
            .sorted { key($0) > key($1) }
            .filter { message in before.map { key(message) < ($0.createdAt.rawValue, $0.id.uuidString) } ?? true }
        let page = Array(older.prefix(limit))
        let next = older.count > page.count ? try page.last.map { try ChatCursor(createdAt: $0.createdAt, id: $0.id) } : nil
        return ChatPage(messages: page, nextCursor: next)
    }

    public func sendMessage(_ body: String, in scope: TripScope) throws {
        let me = try check(scope, writing: true)
        messages.append(ChatMessage(id: UUID(), tripID: scope.tripID, authorID: user.id, authorName: me.name, body: body,
                                    kind: .message, createdAt: Self.timestamp(now())))
    }

    public func importChat(_ lines: [ImportedLine], in scope: TripScope) throws {
        guard try check(scope).role == .owner else { throw RepositoryError.accessDenied }
        guard !messages.contains(where: { $0.tripID == scope.tripID }) else { throw RepositoryError.conflict }
        addImported(lines, trip: scope.tripID)
    }

    // MARK: Helpers

    @discardableResult
    private func check(_ scope: TripScope, writing: Bool = false, organizing: Bool = false) throws -> TripMember {
        guard scope.userID == user.id else { throw RepositoryError.staleScope }
        guard let me = members.first(where: { $0.tripID == scope.tripID && $0.userID == user.id }) else { throw RepositoryError.revokedMembership }
        if writing && me.role == .viewer { throw RepositoryError.accessDenied }
        if organizing && me.role != .owner && me.role != .organizer { throw RepositoryError.accessDenied }
        return me
    }

    private func rows<Row>(_ all: [Row], _ trip: KeyPath<Row, UUID>, _ scope: TripScope, _ page: PageRequest) throws -> [Row] {
        try check(scope)
        return slice(all.filter { $0[keyPath: trip] == scope.tripID }, page)
    }

    private func slice<Row>(_ rows: [Row], _ page: PageRequest) -> [Row] {
        Array(rows.dropFirst(page.offset).prefix(page.limit))
    }

    private func member(from draft: MemberDraft, trip: UUID) -> TripMember {
        TripMember(id: UUID(), tripID: trip, name: draft.name, email: draft.email, role: draft.role, color: draft.color, joined: false)
    }

    private func item(from draft: PackingItemDraft, trip: UUID) -> PackingItem {
        PackingItem(id: UUID(), tripID: trip, memberID: draft.memberID, name: draft.name, category: draft.category,
                    qty: draft.qty, required: draft.required, packed: draft.packed, status: draft.status, day: draft.day,
                    activityID: draft.activityID, lastMinute: draft.lastMinute, notes: draft.notes, productUrl: draft.productURL,
                    store: draft.store, estPrice: draft.estPrice, createdAt: Self.timestamp(now()))
    }

    private func addImported(_ lines: [ImportedLine], trip: UUID) {
        let start = now().addingTimeInterval(-Double(lines.count))
        for (index, line) in lines.enumerated() {
            messages.append(ChatMessage(id: UUID(), tripID: trip, authorName: line.sender ?? "", body: line.body, kind: .message,
                                        createdAt: Self.timestamp(start.addingTimeInterval(Double(index)))))
        }
    }

    private static func timestamp(_ date: Date) -> DatabaseTimestamp {
        try! DatabaseTimestamp(date.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true)))
    }

    /// The phone's own calendar day, `offset` days away.
    private static func day(_ offset: Int, from date: Date) -> LocalDate {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let parts = calendar.dateComponents([.year, .month, .day], from: calendar.date(byAdding: .day, value: offset, to: date)!)
        return try! LocalDate(String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!))
    }
}

private extension FieldChange {
    func applied(to old: Value?) -> Value? {
        switch self {
        case .unchanged: old
        case .set(let new): new
        case .clear: nil
        }
    }
}
