import Foundation
import MockPackerContracts
import MockPackerShell
import MockPackerTripUI

/// Connects the trip and packing screens to the trip services.
struct TripDataAdapter: TripDataProviding {
    let user: SignedInUser
    let backend: TripBackend

    // MARK: Trips

    func fetchTrips() async throws -> [TripSummary] {
        try await TripDataError.rewording {
            let services = try await backend.services(nil)
            return try await allPages { try await services.trips(userID: user.id, page: $0) }.map(TripSummary.init)
        }
    }

    func fetchTripDetail(tripId: String) async throws -> TripDetailSnapshot {
        try await inTrip(tripId) { services, scope in
            var detail = TripDetailSnapshot(trip: TripSummary(try await services.trip(in: scope)))
            // A task group, because `async let` with these services crashes the Swift 6.2 runtime.
            try await withThrowingTaskGroup(of: (@Sendable (inout TripDetailSnapshot) -> Void).self) { group in
                group.addTask {
                    let rows = try await allPages { try await services.members(in: scope, page: $0) }
                    let me = rows.first { $0.userID == scope.userID }
                    return {
                        $0.members = rows.map(TripMemberSummary.init)
                        $0.currentMemberId = me?.id.uuidString
                        $0.currentUserRole = me.map { .init($0.role) } ?? .viewer
                    }
                }
                group.addTask {
                    let rows = try await allPages { try await services.activities(in: scope, page: $0) }
                    return { $0.activities = rows.map(TripActivitySummary.init) }
                }
                group.addTask {
                    let rows = try await allPages { try await services.packingItems(in: scope, page: $0) }
                    return { $0.items = rows.map(PackingItemModel.init) }
                }
                group.addTask {
                    let rows = try await allPages { try await services.outfits(in: scope, page: $0) }
                    return { $0.outfits = rows.map(TripOutfitSummary.init) }
                }
                group.addTask {
                    let rows = try await allPages { try await services.themes(in: scope, page: $0) }
                    return { $0.themes = rows.map(TripThemeSummary.init) }
                }
                group.addTask {
                    let rows = try await allPages { try await services.shipments(in: scope, page: $0) }
                    return { $0.shipments = rows.map(TripShipmentSummary.init) }
                }
                group.addTask {
                    let rows = try await services.feed(in: scope, page: PageRequest(limit: 20))
                    return { $0.feed = rows.map(TripFeedSummary.init) }
                }
                for try await fill in group { fill(&detail) }
            }
            return detail
        }
    }

    func seedDemoTrip() async throws -> TripSummary {
        try await TripDataError.rewording {
            let id = try await backend.services(nil).seedDemo(userID: user.id)
            return TripSummary(try await backend.services(id).trip(in: TripScope(userID: user.id, tripID: id)))
        }
    }

    func deleteTrip(tripId: String) async throws {
        // Contracts has no way to delete a trip yet.
        throw TripDataError("Deleting a trip isn’t available in the app yet. Use the MockPacker website.")
    }

    func redeemInvite(code: String) async throws -> TripSummary {
        try await TripDataError.rewording {
            TripSummary(try await backend.redeem(typed: code, userID: user.id))
        }
    }

    // MARK: Packing

    func addPackingItem(tripId: String, draft: MockPackerTripUI.PackingItemDraft) async throws -> PackingItemModel {
        try await inTrip(tripId) { services, scope in
            let id = try await services.addPackingItem(MockPackerContracts.PackingItemDraft(draft), in: scope)
            return try await item(id, services, scope)
        }
    }

    func updatePackingItem(
        tripId: String, itemId: String, draft: MockPackerTripUI.PackingItemDraft
    ) async throws -> PackingItemModel {
        try await inTrip(tripId) { services, scope in
            let id = try UUID(screenID: itemId)
            try await services.updatePackingItem(id: id, fields: try PackingItemPatch(draft), in: scope)
            return try await item(id, services, scope)
        }
    }

    func setPackingItemPacked(tripId: String, itemId: String, packed: Bool) async throws {
        try await inTrip(tripId) { services, scope in
            try await services.updatePackingItem(id: UUID(screenID: itemId), fields: PackingItemPatch(packed: packed), in: scope)
        }
    }

    func duplicatePackingItem(tripId: String, itemId: String) async throws -> PackingItemModel {
        let original = try await inTrip(tripId) { services, scope in try await item(UUID(screenID: itemId), services, scope) }
        return try await addPackingItem(tripId: tripId, draft: MockPackerTripUI.PackingItemDraft(from: original))
    }

    func deletePackingItem(tripId: String, itemId: String) async throws {
        try await inTrip(tripId) { services, scope in
            try await services.removePackingItem(id: UUID(screenID: itemId), in: scope)
        }
    }

    private func item(_ id: UUID, _ services: any TripServices, _ scope: TripScope) async throws -> PackingItemModel {
        let items = try await allPages { try await services.packingItems(in: scope, page: $0) }
        guard let item = items.first(where: { $0.id == id }) else { throw RepositoryError.conflict }
        return PackingItemModel(item)
    }

    private func inTrip<T>(_ tripId: String, _ work: (any TripServices, TripScope) async throws -> T) async throws -> T {
        try await TripDataError.rewording {
            let id = try UUID(screenID: tripId)
            return try await work(backend.services(id), TripScope(userID: user.id, tripID: id))
        }
    }
}

// MARK: - Contracts to screen models

private extension MockPackerTripUI.TripRole {
    /// An unknown role gets the fewest rights.
    init(_ role: MockPackerContracts.TripRole) { self = Self(rawValue: role.rawValue) ?? .viewer }
}

private extension TripSummary {
    init(_ trip: Trip) {
        self.init(
            id: trip.id.uuidString, ownerId: trip.ownerID.uuidString, name: trip.name,
            tripType: .init(rawValue: trip.tripType.rawValue) ?? .group, city: trip.city, region: trip.region,
            country: trip.country, startDate: trip.startDate.rawValue, endDate: trip.endDate.rawValue,
            isDemo: trip.isDemo, travelersCount: trip.travelersCount
        )
    }
}

private extension TripMemberSummary {
    init(_ member: TripMember) {
        self.init(
            id: member.id.uuidString, userId: member.userID?.uuidString, name: member.name, email: member.email,
            role: .init(member.role), colorHex: member.color, joined: member.joined
        )
    }
}

private extension TripActivitySummary {
    init(_ activity: Activity) {
        self.init(id: activity.id.uuidString, name: activity.name, kind: activity.kind,
                  date: activity.date?.rawValue, dressCode: activity.dressCode)
    }
}

private extension TripOutfitSummary {
    init(_ outfit: Outfit) {
        self.init(id: outfit.id.uuidString, memberId: outfit.memberID.uuidString, date: outfit.date.rawValue, chosen: outfit.chosen)
    }
}

private extension TripThemeSummary {
    init(_ theme: Theme) {
        self.init(id: theme.id.uuidString, name: theme.name, date: theme.date?.rawValue,
                  status: .init(rawValue: theme.status.rawValue) ?? .proposed)
    }
}

private extension TripShipmentSummary {
    init(_ shipment: Shipment) {
        self.init(id: shipment.id.uuidString, packingItemId: shipment.packingItemID?.uuidString, carrier: shipment.carrier,
                  retailer: shipment.retailer, status: .init(rawValue: shipment.status.rawValue) ?? .exception,
                  etaDate: shipment.etaDate?.rawValue)
    }
}

private extension TripFeedSummary {
    init(_ entry: FeedEntry) {
        self.init(id: entry.id.uuidString, actorName: entry.actorName, kind: entry.kind, message: entry.message,
                  createdAt: entry.createdAt.date ?? .now)
    }
}

private extension PackingItemModel {
    init(_ item: PackingItem) {
        self.init(
            id: item.id.uuidString, tripId: item.tripID.uuidString, memberId: item.memberID?.uuidString, name: item.name,
            category: item.category, qty: item.qty, required: item.required, packed: item.packed,
            status: .init(rawValue: item.status.rawValue) ?? .need, day: item.day?.rawValue,
            activityId: item.activityID?.uuidString, lastMinute: item.lastMinute, notes: item.notes, store: item.store,
            estPrice: item.estPrice, productUrl: item.productUrl
        )
    }
}

// MARK: - Screen edits to Contracts

private extension MockPackerTripUI.PackingItemDraft {
    /// Only web links may be saved, as on the website.
    func checkedLink() throws -> String? {
        try productUrl.map { url in
            guard let safe = TripDateFormatting.validatedWebURL(url) else { throw TripDataError(TripDateFormatting.invalidLinkMessage) }
            return safe
        }
    }
}

private extension MockPackerContracts.PackingItemDraft {
    init(_ draft: MockPackerTripUI.PackingItemDraft) throws {
        self.init(
            name: draft.name, category: draft.category, qty: draft.qty, required: draft.required,
            status: .init(rawValue: draft.status.rawValue) ?? .need, memberID: try draft.memberId.map(UUID.init(screenID:)),
            day: try draft.day.map { try LocalDate($0) }, activityID: try draft.activityId.map(UUID.init(screenID:)),
            lastMinute: draft.lastMinute, notes: draft.notes, productURL: try draft.checkedLink(),
            store: draft.store, estPrice: draft.estPrice
        )
    }
}

private extension PackingItemPatch {
    /// The editor shows every field, so an empty one means "clear it".
    init(_ draft: MockPackerTripUI.PackingItemDraft) throws {
        self.init(
            name: draft.name, category: draft.category, qty: draft.qty, required: draft.required,
            status: .init(rawValue: draft.status.rawValue) ?? .need, lastMinute: draft.lastMinute,
            memberID: .init(try draft.memberId.map(UUID.init(screenID:))), day: .init(try draft.day.map { try LocalDate($0) }),
            activityID: .init(try draft.activityId.map(UUID.init(screenID:))), notes: .init(draft.notes),
            productURL: .init(try draft.checkedLink()), store: .init(draft.store), estPrice: .init(draft.estPrice)
        )
    }
}

private extension FieldChange {
    init(_ value: Value?) { self = value.map(Self.set) ?? .clear }
}
