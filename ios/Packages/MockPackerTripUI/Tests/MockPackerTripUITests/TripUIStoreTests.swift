import Foundation
import MockPackerUIStyle
import XCTest
@testable import MockPackerTripUI

// MARK: - Controllable Async Provider for Concurrency Tests

private actor ControlledTripProvider: TripDataProviding {
    struct ToggleCall: Equatable, Sendable {
        let tripId: String
        let itemId: String
        let packed: Bool
    }

    var trips: [TripSummary]
    var snapshots: [String: TripDetailSnapshot]
    private(set) var toggleCalls: [ToggleCall] = []

    // Deterministic continuation gates keyed by arbitrary tag (e.g. "detail:trip-a", "toggle:item-1:1").
    private var pausedKeys: Set<String> = []
    private var detailErrorByTrip: [String: Error] = [:]
    private var toggleErrorsByKey: [String: [Error]] = [:]
    private var startedWaiters: [String: [CheckedContinuation<Void, Never>]] = [:]
    private var startedKeys: Set<String> = []
    private var resumeWaiters: [String: CheckedContinuation<Void, Never>] = [:]
    private var toggleInvocationCount: [String: Int] = [:]

    init(trips: [TripSummary], snapshots: [String: TripDetailSnapshot]) {
        self.trips = trips
        self.snapshots = snapshots
    }

    func pause(_ key: String) {
        pausedKeys.insert(key)
    }

    func failDetail(tripId: String, message: String) {
        detailErrorByTrip[tripId] = NSError(
            domain: "TripUIStoreTests", code: 1, userInfo: [NSLocalizedDescriptionKey: message]
        )
    }

    func queueToggleError(tripId: String, itemId: String, message: String) {
        let k = "\(tripId):\(itemId)"
        let err = NSError(
            domain: "TripUIStoreTests", code: 2, userInfo: [NSLocalizedDescriptionKey: message]
        )
        toggleErrorsByKey[k, default: []].append(err)
    }

    func waitUntilStarted(_ key: String) async {
        if startedKeys.contains(key) { return }
        await withCheckedContinuation { cont in
            startedWaiters[key, default: []].append(cont)
        }
    }

    func resume(_ key: String) {
        pausedKeys.remove(key)
        if let waiter = resumeWaiters.removeValue(forKey: key) {
            waiter.resume()
        }
    }

    private func gate(_ key: String) async {
        guard pausedKeys.contains(key) else { return }
        startedKeys.insert(key)
        if let waiters = startedWaiters.removeValue(forKey: key) {
            for w in waiters { w.resume() }
        }
        await withCheckedContinuation { cont in
            resumeWaiters[key] = cont
        }
    }

    func fetchTrips() async throws -> [TripSummary] {
        trips
    }

    func fetchTripDetail(tripId: String) async throws -> TripDetailSnapshot {
        await gate("detail:\(tripId)")
        if let err = detailErrorByTrip[tripId] {
            throw err
        }
        guard let snapshot = snapshots[tripId] else {
            throw NSError(domain: "TripUIStoreTests", code: 404, userInfo: [NSLocalizedDescriptionKey: "Missing trip"])
        }
        return snapshot
    }

    func seedDemoTrip() async throws -> TripSummary {
        trips[0]
    }

    func deleteTrip(tripId: String) async throws {
        trips.removeAll { $0.id == tripId }
        snapshots.removeValue(forKey: tripId)
    }

    func redeemInvite(code: String) async throws -> TripSummary {
        trips[0]
    }

    func addPackingItem(tripId: String, draft: PackingItemDraft) async throws -> PackingItemModel {
        await gate("add:\(draft.name)")
        let item = PackingItemModel(
            id: "added-\(draft.name)",
            tripId: tripId,
            memberId: draft.memberId,
            name: draft.name,
            category: draft.category,
            qty: draft.qty,
            required: draft.required,
            packed: false,
            status: draft.status
        )
        snapshots[tripId]?.items.append(item)
        return item
    }

    func updatePackingItem(tripId: String, itemId: String, draft: PackingItemDraft) async throws -> PackingItemModel {
        await gate("update:\(itemId)")
        guard var snap = snapshots[tripId],
              let idx = snap.items.firstIndex(where: { $0.id == itemId })
        else {
            throw NSError(domain: "TripUIStoreTests", code: 404)
        }
        var item = snap.items[idx]
        item.name = draft.name
        item.qty = draft.qty
        item.status = draft.status
        snap.items[idx] = item
        snapshots[tripId] = snap
        return item
    }

    func setPackingItemPacked(tripId: String, itemId: String, packed: Bool) async throws {
        toggleCalls.append(ToggleCall(tripId: tripId, itemId: itemId, packed: packed))
        let countKey = "\(tripId):\(itemId)"
        let invocation = (toggleInvocationCount[countKey] ?? 0) + 1
        toggleInvocationCount[countKey] = invocation
        await gate("toggle:\(itemId):\(invocation)")
        if var errs = toggleErrorsByKey[countKey], !errs.isEmpty {
            let err = errs.removeFirst()
            toggleErrorsByKey[countKey] = errs
            throw err
        }
        if var snap = snapshots[tripId],
           let idx = snap.items.firstIndex(where: { $0.id == itemId }) {
            snap.items[idx].packed = packed
            snapshots[tripId] = snap
        }
    }

    func duplicatePackingItem(tripId: String, itemId: String) async throws -> PackingItemModel {
        let copy = PackingItemModel(id: "copy-\(itemId)", tripId: tripId, name: "Copy")
        snapshots[tripId]?.items.append(copy)
        return copy
    }

    func deletePackingItem(tripId: String, itemId: String) async throws {
        snapshots[tripId]?.items.removeAll { $0.id == itemId }
    }
}

// MARK: - Unit Tests

@MainActor
final class TripUIStoreTests: XCTestCase {
    private let tripA = TripSummary(
        id: "trip-a", name: "Trip A", city: "Maui",
        startDate: "2027-08-01", endDate: "2027-08-05"
    )
    private let tripB = TripSummary(
        id: "trip-b", name: "Trip B", city: "Lisbon",
        startDate: "2027-09-01", endDate: "2027-09-06"
    )

    private func makeProvider() -> ControlledTripProvider {
        let snapA = TripDetailSnapshot(
            trip: tripA,
            currentUserRole: .owner,
            items: [
                PackingItemModel(id: "item-a1", tripId: "trip-a", name: "Passport", category: "Travel documents", packed: false),
                PackingItemModel(id: "item-a2", tripId: "trip-a", name: "Hat", category: "Clothing", packed: false),
            ]
        )
        let snapB = TripDetailSnapshot(
            trip: tripB,
            currentUserRole: .owner,
            items: [
                PackingItemModel(id: "item-b1", tripId: "trip-b", name: "Jacket", category: "Outerwear", packed: false),
            ]
        )
        return ControlledTripProvider(
            trips: [tripA, tripB],
            snapshots: ["trip-a": snapA, "trip-b": snapB]
        )
    }

    func testOutOfOrderTripSwitchIgnoresLateSuccessAndLateError() async {
        let provider = makeProvider()
        await provider.pause("detail:trip-a")
        let store = TripUIStore(
            provider: provider,
            initialTrips: .loaded([tripA, tripB]),
            initialDetail: .loaded(nil)
        )

        // Start loading A (paused), then switch to B (completes immediately).
        let loadA = Task { await store.selectTrip(id: "trip-a") }
        await provider.waitUntilStarted("detail:trip-a")
        await store.selectTrip(id: "trip-b")
        XCTAssertEqual(store.activeTripId, "trip-b")
        XCTAssertEqual(store.activeSnapshot?.trip.id, "trip-b")

        // Resume A (success) — must not overwrite B.
        await provider.resume("detail:trip-a")
        await loadA.value
        XCTAssertEqual(store.activeTripId, "trip-b")
        XCTAssertEqual(store.activeSnapshot?.trip.id, "trip-b")

        // Repeat with A failing after switching to B — error must not clobber B.
        await provider.failDetail(tripId: "trip-a", message: "Trip A failed")
        await provider.pause("detail:trip-a")
        let failA = Task { await store.selectTrip(id: "trip-a") }
        await provider.waitUntilStarted("detail:trip-a")
        await store.selectTrip(id: "trip-b")
        await provider.resume("detail:trip-a")
        await failA.value

        XCTAssertEqual(store.activeTripId, "trip-b")
        XCTAssertEqual(store.activeSnapshot?.trip.id, "trip-b")
    }

    func testConcurrentItemMutationsApplyToLatestSnapshotWithoutClobbering() async {
        let provider = makeProvider()
        await provider.pause("add:Sunscreen")
        let store = TripUIStore(
            provider: provider,
            initialTrips: .loaded([tripA, tripB]),
            initialDetail: .loaded(nil)
        )
        await store.selectTrip(id: "trip-a")

        let addFirst = Task { await store.addItem(PackingItemDraft(name: "Sunscreen", category: "Toiletries")) }
        await provider.waitUntilStarted("add:Sunscreen")

        // Second mutation finishes while the first is still awaiting.
        let secondError = await store.addItem(PackingItemDraft(name: "Charger", category: "Chargers"))
        XCTAssertNil(secondError)

        await provider.resume("add:Sunscreen")
        let firstError = await addFirst.value
        XCTAssertNil(firstError)

        let names = Set(store.activeSnapshot?.items.map(\.name) ?? [])
        XCTAssertTrue(names.contains("Sunscreen"))
        XCTAssertTrue(names.contains("Charger"))
        XCTAssertEqual(names.count, 4)
    }

    func testSwitchTripsAndRetryNeverPairsFailedItemWithActiveTrip() async {
        let provider = makeProvider()
        await provider.queueToggleError(tripId: "trip-a", itemId: "item-a1", message: "Network timeout")
        let store = TripUIStore(
            provider: provider,
            initialTrips: .loaded([tripA, tripB]),
            initialDetail: .loaded(nil)
        )
        await store.selectTrip(id: "trip-a")

        // Toggle item-a1 on Trip A -> fails and stays queued under Trip A.
        await store.togglePacked(itemId: "item-a1")
        if case .failed = store.itemSyncStates["item-a1"] {} else {
            XCTFail("Expected failed sync state for item-a1")
        }

        // Switch to Trip B and tap Retry -> Trip B has no pending edits, so item-a1
        // must NEVER be sent with trip-b.
        await store.selectTrip(id: "trip-b")
        XCTAssertNil(store.itemSyncStates["item-a1"])
        await store.retrySync()

        let calls = await provider.toggleCalls
        XCTAssertFalse(calls.contains { $0.tripId == "trip-b" && $0.itemId == "item-a1" })
        XCTAssertEqual(calls.count, 1)

        // Switching back to Trip A preserves its pending overlay & retries with trip-a.
        await store.selectTrip(id: "trip-a")
        XCTAssertEqual(store.activeSnapshot?.items.first(where: { $0.id == "item-a1" })?.packed, true)
        await store.retrySync()

        let finalCalls = await provider.toggleCalls
        XCTAssertEqual(finalCalls.last, .init(tripId: "trip-a", itemId: "item-a1", packed: true))
        XCTAssertEqual(store.itemSyncStates["item-a1"], .synced)
    }

    func testSecondToggleDuringInFlightRequestIsNotErased() async {
        let provider = makeProvider()
        await provider.pause("toggle:item-a1:1")
        let store = TripUIStore(
            provider: provider,
            initialTrips: .loaded([tripA]),
            initialDetail: .loaded(nil)
        )
        await store.selectTrip(id: "trip-a")

        // First toggle (true) starts and suspends in flight.
        let first = Task { await store.togglePacked(itemId: "item-a1") }
        await provider.waitUntilStarted("toggle:item-a1:1")

        // Second toggle (false) happens while first is in flight and completes immediately.
        await store.togglePacked(itemId: "item-a1")
        XCTAssertEqual(store.activeSnapshot?.items.first(where: { $0.id == "item-a1" })?.packed, false)

        // First toggle finishes late — must NOT overwrite or clear a newer pending/failed op.
        await provider.resume("toggle:item-a1:1")
        await first.value

        XCTAssertEqual(store.activeSnapshot?.items.first(where: { $0.id == "item-a1" })?.packed, false)
        XCTAssertEqual(store.itemSyncStates["item-a1"], .synced)
    }

    func testSecondToggleDuringRetryIsNotErasedByRetryCompletion() async {
        let provider = makeProvider()
        await provider.queueToggleError(tripId: "trip-a", itemId: "item-a1", message: "Offline")
        let store = TripUIStore(
            provider: provider,
            initialTrips: .loaded([tripA]),
            initialDetail: .loaded(nil)
        )
        await store.selectTrip(id: "trip-a")

        // Queue a failed toggle on item-a1.
        await store.togglePacked(itemId: "item-a1")
        XCTAssertEqual(store.activeSnapshot?.items.first(where: { $0.id == "item-a1" })?.packed, true)

        // Pause the retry (invocation #2) and enqueue a new failing toggle on item-a2 during retry.
        await provider.pause("toggle:item-a1:2")
        await provider.queueToggleError(tripId: "trip-a", itemId: "item-a2", message: "Still flaky")

        let retryTask = Task { await store.retrySync() }
        await provider.waitUntilStarted("toggle:item-a1:2")

        await store.togglePacked(itemId: "item-a2")
        await provider.resume("toggle:item-a1:2")
        await retryTask.value

        // item-a1 succeeded, while item-a2 (queued during retry) must NOT have been wiped!
        XCTAssertEqual(store.itemSyncStates["item-a1"], .synced)
        if case .failed = store.itemSyncStates["item-a2"] {} else {
            XCTFail("Expected item-a2 to remain failed rather than erased by retry completion")
        }
    }

    func testSafeWebURLValidation() {
        XCTAssertEqual(
            TripDateFormatting.validatedWebURL("https://example.com/item?id=1"),
            "https://example.com/item?id=1"
        )
        XCTAssertEqual(
            TripDateFormatting.validatedWebURL("http://shop.example.org/shirt"),
            "http://shop.example.org/shirt"
        )
        XCTAssertNil(TripDateFormatting.validatedWebURL("javascript:alert(1)"))
        XCTAssertNil(TripDateFormatting.validatedWebURL("ftp://example.com/file"))
        XCTAssertNil(TripDateFormatting.validatedWebURL("https://"))
        XCTAssertNil(TripDateFormatting.validatedWebURL("   "))
    }
}
