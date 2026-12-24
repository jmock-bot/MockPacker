import Foundation
import MockPackerUIStyle

/// Deterministic mock fixtures and interactive in-memory providers for SwiftUI `#Preview`s
/// and Mac compilation testing without any network or Supabase credentials.
public enum TripUIFixtures: Sendable {
    public static let tripId = "demo-trip-maui"
    public static let secondaryTripId = "trip-lisbon-fall"

    /// Generates an ISO date string `offsetDays` from today in the local calendar.
    public static func isoOffset(_ offsetDays: Int, from now: Date = Date()) -> String {
        let calendar = Calendar.current
        let target = calendar.date(byAdding: .day, value: offsetDays, to: calendar.startOfDay(for: now)) ?? now
        let comps = calendar.dateComponents([.year, .month, .day], from: target)
        return String(format: "%04d-%02d-%02d", comps.year ?? 2026, comps.month ?? 8, comps.day ?? 14)
    }

    public static var sampleTrips: [TripSummary] {
        [
            TripSummary(
                id: tripId,
                ownerId: "user-maya",
                name: "Maui Beach Week",
                tripType: .group,
                city: "Kihei",
                region: "HI",
                country: "United States",
                startDate: isoOffset(5),
                endDate: isoOffset(9),
                isDemo: true,
                travelersCount: 4
            ),
            TripSummary(
                id: secondaryTripId,
                ownerId: "user-maya",
                name: "Lisbon Getaway",
                tripType: .group,
                city: "Lisbon",
                region: "",
                country: "Portugal",
                startDate: isoOffset(42),
                endDate: isoOffset(48),
                isDemo: false,
                travelersCount: 3
            ),
        ]
    }

    public static var sampleMembers: [TripMemberSummary] {
        [
            TripMemberSummary(id: "m-maya", userId: "user-maya", name: "Maya", role: .owner, colorHex: "#0e7490", joined: true),
            TripMemberSummary(id: "m-jon", userId: "user-jon", name: "Jon", role: .organizer, colorHex: "#a16207", joined: true),
            TripMemberSummary(id: "m-priya", userId: "user-priya", name: "Priya", role: .traveler, colorHex: "#15803d", joined: true),
            TripMemberSummary(id: "m-devon", userId: nil, name: "Devon", role: .traveler, colorHex: "#7c3aed", joined: false),
        ]
    }

    public static var sampleSnapshot: TripDetailSnapshot {
        let start = isoOffset(5)
        let day2 = isoOffset(6)
        let day3 = isoOffset(7)
        let day4 = isoOffset(8)
        let day5 = isoOffset(9)

        let activities: [TripActivitySummary] = [
            TripActivitySummary(id: "a-beach", name: "Wailea Beach & Snorkel", kind: "beach", date: day2, dressCode: "swim"),
            TripActivitySummary(id: "a-white", name: "All-White Sunset Dinner", kind: "formal_dinner", date: day3, dressCode: "themed"),
            TripActivitySummary(id: "a-hike", name: "Pipiwai Bamboo Trail", kind: "hiking", date: day4, dressCode: "athletic"),
        ]

        let themes: [TripThemeSummary] = [
            TripThemeSummary(id: "th-white", name: "All-White Night", date: day3, status: .approved),
            TripThemeSummary(id: "th-aloha", name: "Tropical Aloha Brunch", date: day4, status: .voting),
        ]

        let items: [PackingItemModel] = [
            PackingItemModel(
                id: "i-id", tripId: tripId, memberId: "m-maya",
                name: "Driver’s license / ID", category: "Travel documents",
                qty: 1, required: true, packed: true, status: .own, lastMinute: true
            ),
            PackingItemModel(
                id: "i-board", tripId: tripId, memberId: "m-maya",
                name: "Boarding passes (mobile or printed)", category: "Travel documents",
                qty: 1, required: true, packed: false, status: .own, lastMinute: true
            ),
            PackingItemModel(
                id: "i-linen", tripId: tripId, memberId: "m-maya",
                name: "White linen button-down", category: "Clothing",
                qty: 1, required: true, packed: false, status: .ordered,
                day: day3, activityId: "a-white", store: "J.Crew", estPrice: 89.50,
                productUrl: "https://example.com/white-linen-shirt"
            ),
            PackingItemModel(
                id: "i-swim-m", tripId: tripId, memberId: "m-maya",
                name: "Swimsuit", category: "Clothing",
                qty: 2, required: true, packed: true, status: .own,
                day: day2, activityId: "a-beach"
            ),
            PackingItemModel(
                id: "i-sandals", tripId: tripId, memberId: "m-jon",
                name: "Sandals / flip-flops", category: "Shoes",
                qty: 1, required: true, packed: true, status: .delivered,
                day: day2, activityId: "a-beach"
            ),
            PackingItemModel(
                id: "i-trail", tripId: tripId, memberId: "m-priya",
                name: "Trail runners", category: "Shoes",
                qty: 1, required: true, packed: false, status: .need,
                day: day4, activityId: "a-hike", notes: "Waterproof grip for muddy trail"
            ),
            PackingItemModel(
                id: "i-spf", tripId: tripId, memberId: nil,
                name: "Sunscreen (reef-safe SPF 50)", category: "Toiletries",
                qty: 2, required: true, packed: false, status: .need,
                day: day2, activityId: "a-beach", notes: "Hawaii requires oxybenzone-free"
            ),
            PackingItemModel(
                id: "i-charger", tripId: tripId, memberId: "m-jon",
                name: "Phone charger + USB-C cable", category: "Chargers",
                qty: 1, required: true, packed: false, status: .own, lastMinute: true
            ),
            PackingItemModel(
                id: "i-powerbank", tripId: tripId, memberId: nil,
                name: "Portable power bank", category: "Electronics",
                qty: 1, required: false, packed: true, status: .own
            ),
            PackingItemModel(
                id: "i-snorkel", tripId: tripId, memberId: "m-devon",
                name: "Snorkel mask + dry tube", category: "Activity-specific",
                qty: 1, required: false, packed: false, status: .considering,
                day: day2, activityId: "a-beach"
            ),
        ]

        let shipments: [TripShipmentSummary] = [
            TripShipmentSummary(
                id: "sh-1", packingItemId: "i-linen", carrier: "ups",
                retailer: "J.Crew", status: .delayed, etaDate: isoOffset(6)
            ),
            TripShipmentSummary(
                id: "sh-2", packingItemId: "i-sandals", carrier: "fedex",
                retailer: "REI", status: .delivered, etaDate: isoOffset(-1)
            ),
        ]

        let weather: [TripWeatherSummary] = [
            TripWeatherSummary(date: start, tMax: 84, tMin: 71, precipProb: 15, weatherCode: 1),
            TripWeatherSummary(date: day2, tMax: 86, tMin: 72, precipProb: 10, weatherCode: 0),
            TripWeatherSummary(date: day3, tMax: 83, tMin: 70, precipProb: 35, weatherCode: 2),
            TripWeatherSummary(date: day4, tMax: 81, tMin: 69, precipProb: 55, weatherCode: 61),
            TripWeatherSummary(date: day5, tMax: 85, tMin: 71, precipProb: 15, weatherCode: 1),
        ]

        let feed: [TripFeedSummary] = [
            TripFeedSummary(
                id: "f-1", actorName: "Jon", kind: "packed",
                message: "packed Sandals / flip-flops",
                createdAt: Date().addingTimeInterval(-1800)
            ),
            TripFeedSummary(
                id: "f-2", actorName: "Priya", kind: "theme",
                message: "voted for Tropical Aloha Brunch",
                createdAt: Date().addingTimeInterval(-7200)
            ),
            TripFeedSummary(
                id: "f-3", actorName: "Maya", kind: "shipping",
                message: "added UPS tracking for White linen button-down",
                createdAt: Date().addingTimeInterval(-21600)
            ),
        ]

        return TripDetailSnapshot(
            trip: sampleTrips[0],
            currentUserRole: .owner,
            currentMemberId: "m-maya",
            members: sampleMembers,
            activities: activities,
            items: items,
            outfits: [
                TripOutfitSummary(id: "o-1", memberId: "m-jon", date: day3, chosen: true),
            ],
            themes: themes,
            shipments: shipments,
            weather: weather,
            feed: feed
        )
    }

    public static var viewerSnapshot: TripDetailSnapshot {
        var snap = sampleSnapshot
        snap.currentUserRole = .viewer
        return snap
    }

    public static var emptyItemsSnapshot: TripDetailSnapshot {
        var snap = sampleSnapshot
        snap.items = []
        snap.shipments = []
        snap.weather = []
        snap.feed = []
        return snap
    }
}

/// In-memory mock provider for previews and local development without Supabase.
public actor MockTripDataProvider: TripDataProviding {
    public enum Mode: Sendable {
        case populated
        case empty
        case failing(String)
    }

    private var trips: [TripSummary]
    private var details: [String: TripDetailSnapshot]
    private let mode: Mode

    public init(mode: Mode = .populated) {
        self.mode = mode
        switch mode {
        case .populated:
            self.trips = TripUIFixtures.sampleTrips
            self.details = [
                TripUIFixtures.tripId: TripUIFixtures.sampleSnapshot,
                TripUIFixtures.secondaryTripId: TripDetailSnapshot(
                    trip: TripUIFixtures.sampleTrips[1],
                    currentUserRole: .owner,
                    currentMemberId: "m-maya",
                    members: Array(TripUIFixtures.sampleMembers.prefix(3)),
                    items: []
                ),
            ]
        case .empty, .failing:
            self.trips = []
            self.details = [:]
        }
    }

    private func throwIfFailing() throws {
        if case .failing(let message) = mode {
            throw NSError(domain: "MockPackerTripUI", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
        }
    }

    public func fetchTrips() async throws -> [TripSummary] {
        try throwIfFailing()
        return trips
    }

    public func fetchTripDetail(tripId: String) async throws -> TripDetailSnapshot {
        try throwIfFailing()
        if let found = details[tripId] { return found }
        throw NSError(domain: "MockPackerTripUI", code: 404, userInfo: [NSLocalizedDescriptionKey: "Trip not found."])
    }

    public func seedDemoTrip() async throws -> TripSummary {
        try throwIfFailing()
        let demo = TripUIFixtures.sampleTrips[0]
        if !trips.contains(where: { $0.id == demo.id }) {
            trips.insert(demo, at: 0)
        }
        details[demo.id] = TripUIFixtures.sampleSnapshot
        return demo
    }

    public func deleteTrip(tripId: String) async throws {
        try throwIfFailing()
        trips.removeAll { $0.id == tripId }
        details.removeValue(forKey: tripId)
    }

    public func redeemInvite(code: String) async throws -> TripSummary {
        try throwIfFailing()
        if code.lowercased() == "invalid" {
            throw NSError(domain: "MockPackerTripUI", code: 400, userInfo: [NSLocalizedDescriptionKey: "That invitation code is not valid."])
        }
        return try await seedDemoTrip()
    }

    public func addPackingItem(tripId: String, draft: PackingItemDraft) async throws -> PackingItemModel {
        try throwIfFailing()
        let item = PackingItemModel(
            id: UUID().uuidString,
            tripId: tripId,
            memberId: draft.memberId,
            name: draft.name,
            category: draft.category,
            qty: draft.qty,
            required: draft.required,
            packed: false,
            status: draft.status,
            day: draft.day,
            activityId: draft.activityId,
            lastMinute: draft.lastMinute,
            notes: draft.notes,
            store: draft.store,
            estPrice: draft.estPrice,
            productUrl: draft.productUrl
        )
        details[tripId]?.items.append(item)
        return item
    }

    public func updatePackingItem(tripId: String, itemId: String, draft: PackingItemDraft) async throws -> PackingItemModel {
        try throwIfFailing()
        guard var snapshot = details[tripId],
              let idx = snapshot.items.firstIndex(where: { $0.id == itemId })
        else {
            throw NSError(domain: "MockPackerTripUI", code: 404, userInfo: [NSLocalizedDescriptionKey: "Item not found."])
        }
        var updated = snapshot.items[idx]
        updated.name = draft.name
        updated.category = draft.category
        updated.qty = draft.qty
        updated.memberId = draft.memberId
        updated.status = draft.status
        updated.required = draft.required
        updated.lastMinute = draft.lastMinute
        updated.day = draft.day
        updated.activityId = draft.activityId
        updated.store = draft.store
        updated.estPrice = draft.estPrice
        updated.productUrl = draft.productUrl
        updated.notes = draft.notes
        snapshot.items[idx] = updated
        details[tripId] = snapshot
        return updated
    }

    public func setPackingItemPacked(tripId: String, itemId: String, packed: Bool) async throws {
        try throwIfFailing()
        guard var snapshot = details[tripId],
              let idx = snapshot.items.firstIndex(where: { $0.id == itemId })
        else { return }
        snapshot.items[idx].packed = packed
        details[tripId] = snapshot
    }

    public func duplicatePackingItem(tripId: String, itemId: String) async throws -> PackingItemModel {
        try throwIfFailing()
        guard var snapshot = details[tripId],
              let source = snapshot.items.first(where: { $0.id == itemId })
        else {
            throw NSError(domain: "MockPackerTripUI", code: 404, userInfo: [NSLocalizedDescriptionKey: "Item not found."])
        }
        let copy = PackingItemModel(
            id: UUID().uuidString,
            tripId: tripId,
            memberId: source.memberId,
            name: "\(source.name) (copy)",
            category: source.category,
            qty: source.qty,
            required: source.required,
            packed: false,
            status: source.status,
            day: source.day,
            activityId: source.activityId,
            lastMinute: source.lastMinute,
            notes: source.notes,
            store: source.store,
            estPrice: source.estPrice,
            productUrl: source.productUrl
        )
        snapshot.items.append(copy)
        details[tripId] = snapshot
        return copy
    }

    public func deletePackingItem(tripId: String, itemId: String) async throws {
        try throwIfFailing()
        details[tripId]?.items.removeAll { $0.id == itemId }
    }
}

/// Pre-configured `TripUIStore` factories for every required preview state.
@MainActor
public enum TripUIPreviewStores {
    public static func populated(
        syncState: MPSyncVisualState = .synced,
        itemSyncStates: [String: PackingItemSyncState] = [:]
    ) -> TripUIStore {
        TripUIStore(
            provider: MockTripDataProvider(mode: .populated),
            initialTrips: .loaded(TripUIFixtures.sampleTrips),
            initialDetail: .loaded(TripUIFixtures.sampleSnapshot),
            activeTripId: TripUIFixtures.tripId,
            syncState: syncState,
            itemSyncStates: itemSyncStates
        )
    }

    public static func viewerOnly() -> TripUIStore {
        TripUIStore(
            provider: MockTripDataProvider(mode: .populated),
            initialTrips: .loaded(TripUIFixtures.sampleTrips),
            initialDetail: .loaded(TripUIFixtures.viewerSnapshot),
            activeTripId: TripUIFixtures.tripId
        )
    }

    public static func emptyItems() -> TripUIStore {
        TripUIStore(
            provider: MockTripDataProvider(mode: .populated),
            initialTrips: .loaded(TripUIFixtures.sampleTrips),
            initialDetail: .loaded(TripUIFixtures.emptyItemsSnapshot),
            activeTripId: TripUIFixtures.tripId
        )
    }

    public static func noTrips() -> TripUIStore {
        TripUIStore(
            provider: MockTripDataProvider(mode: .empty),
            initialTrips: .loaded([]),
            initialDetail: .loaded(nil),
            activeTripId: nil
        )
    }

    public static func loading() -> TripUIStore {
        TripUIStore(
            provider: MockTripDataProvider(mode: .populated),
            initialTrips: .loading,
            initialDetail: .loading,
            activeTripId: nil
        )
    }

    public static func failed() -> TripUIStore {
        TripUIStore(
            provider: MockTripDataProvider(mode: .failing("Couldn’t reach your trips. Check your connection and try again.")),
            initialTrips: .failed("Couldn’t reach your trips. Check your connection and try again."),
            initialDetail: .failed("Couldn’t load this trip right now."),
            activeTripId: nil,
            syncState: .failed(message: "Connection lost while syncing.", pendingCount: 2)
        )
    }
}
