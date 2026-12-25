import Testing
@testable import MockPackerTripUI

@MainActor
struct TripUIStoreTests {
    private let provider = SteppedProvider()
    private let store: TripUIStore

    init() {
        store = TripUIStore(provider: provider)
    }

    private func item(_ id: String) -> PackingItemModel? {
        store.activeSnapshot?.items.first { $0.id == id }
    }

    /// Starts `work` and returns once it is waiting for the provider.
    private func start(_ call: String, _ work: @escaping @MainActor (TripUIStore) async -> Void) async -> Task<Void, Never> {
        let task = Task { await work(store) }
        await provider.waitUntilHeld(call)
        return task
    }

    @Test func aSlowTripCannotReplaceTheOneChosenLater() async {
        await store.loadTrips()
        await provider.hold("detail a")
        let slow = await start("detail a") { await $0.selectTrip(id: "a") }
        await store.selectTrip(id: "b")
        await provider.release("detail a")
        await slow.value
        #expect(store.activeTripId == "b")
        #expect(store.activeSnapshot?.trip.id == "b")
    }

    @Test func aSlowFailureCannotReplaceTheOneChosenLater() async {
        await store.loadTrips()
        await provider.hold("detail a")
        let slow = await start("detail a") { await $0.selectTrip(id: "a") }
        await store.selectTrip(id: "b")
        await provider.release("detail a", failing: true)
        await slow.value
        #expect(store.activeSnapshot?.trip.id == "b")
    }

    @Test func anEditThatFinishesAfterSwitchingTripsStaysOutOfTheNewOne() async {
        await store.loadTrips()
        await provider.hold("add a")
        let add = await start("add a") { _ = await $0.addItem(PackingItemDraft(name: "Hat")) }
        await store.selectTrip(id: "b")
        await provider.release("add a")
        await add.value
        #expect(store.activeSnapshot?.trip.id == "b")
        #expect(store.activeSnapshot?.items.map(\.id) == ["b1"])
    }

    @Test func aSlowEditDoesNotUndoAFasterOne() async {
        await store.loadTrips()
        await provider.hold("add a")
        let add = await start("add a") { _ = await $0.addItem(PackingItemDraft(name: "Hat")) }
        await store.togglePacked(itemId: "a1")
        await provider.release("add a")
        await add.value
        #expect(item("a1")?.packed == true)
        #expect(store.activeSnapshot?.items.contains { $0.name == "Hat" } == true)
    }

    @Test func aFetchThatStartedBeforeAnEditDoesNotUndoIt() async {
        await store.loadTrips()
        await provider.hold("detail a")
        let refresh = await start("detail a") { await $0.loadTripDetail(tripId: "a") }
        await store.togglePacked(itemId: "a1")
        await provider.release("detail a")
        await refresh.value
        #expect(item("a1")?.packed == true)
    }

    @Test func aRetryGoesToTheTripTheItemBelongsTo() async {
        await store.loadTrips()
        await provider.fail("pack a1")
        await store.togglePacked(itemId: "a1")
        #expect(store.itemSyncStates["a1"] == .failed("Something went wrong. Please try again."))
        await store.selectTrip(id: "b")
        await store.retrySync()
        #expect(await provider.packedCalls == ["a/a1 true"])
        #expect(store.syncState == .synced)
    }

    @Test func quickTapsEndOnTheLastValue() async {
        await store.loadTrips()
        await provider.hold("pack a1")
        let first = await start("pack a1") { await $0.togglePacked(itemId: "a1") }
        await store.togglePacked(itemId: "a1")
        #expect(store.syncState == .syncing(pendingCount: 1))
        await provider.release("pack a1")
        await first.value
        #expect(await provider.packedCalls == ["a/a1 true", "a/a1 false"])
        #expect(item("a1")?.packed == false)
        #expect(store.syncState == .synced)
    }

    @Test func aTapDuringARetryIsNotLost() async {
        await store.loadTrips()
        await provider.fail("pack a1")
        await store.togglePacked(itemId: "a1")
        await provider.hold("pack a1")
        let retry = await start("pack a1") { await $0.retrySync() }
        await store.togglePacked(itemId: "a1")
        await provider.release("pack a1")
        await retry.value
        #expect(await provider.packedCalls == ["a/a1 true", "a/a1 false"])
        #expect(store.syncState == .synced)
    }

    @Test func aTripThatIsGoneDropsItsUnsentEdits() async {
        await store.loadTrips()
        await provider.fail("pack a1")
        await store.togglePacked(itemId: "a1")
        await provider.removeTrip("a")
        await store.loadTrips()
        #expect(store.activeSnapshot?.trip.id == "b")
        #expect(store.syncState == .synced)
    }

    @Test func offlineCheckmarksAreRefusedNotLost() async {
        await store.loadTrips()
        store.syncState = .offline(pendingCount: 0)
        await store.togglePacked(itemId: "a1")
        #expect(item("a1")?.packed == false)
        #expect(store.bannerMessage != nil)
        #expect(await provider.packedCalls.isEmpty)
    }

    @Test func viewersCannotEdit() async {
        await provider.setRole(.viewer)
        await store.loadTrips()
        await store.togglePacked(itemId: "a1")
        await store.deleteItem(itemId: "a1")
        #expect(await store.addItem(PackingItemDraft(name: "Hat")) != nil)
        #expect(store.activeSnapshot?.items.map(\.id) == ["a1"])
        #expect(await provider.packedCalls.isEmpty)
    }

    @Test func aMissingRoleIsReadOnly() {
        let trip = TripSummary(id: "a", name: "A", city: "", startDate: "2027-01-01", endDate: "2027-01-02")
        #expect(!TripDetailSnapshot(trip: trip).currentUserRole.canContribute)
    }

    @Test func aDeletedTripDropsItsUnsentEditsEvenIfReloadFails() async {
        await store.loadTrips()
        await provider.fail("pack a1")
        await store.togglePacked(itemId: "a1")
        #expect(store.itemSyncStates["a1"] != nil)

        await provider.fail("trips")
        await store.deleteTrip(id: "a")

        #expect(store.activeTripId == nil)
        #expect(store.activeSnapshot == nil)
        #expect(store.itemSyncStates["a1"] == nil)
        #expect(store.syncState == .synced)
    }

    @Test func anInFlightFetchForADeletedTripDoesNotResurrectIt() async {
        await store.loadTrips()
        await provider.hold("detail a")
        let slowRefresh = await start("detail a") { await $0.loadTripDetail(tripId: "a") }

        await provider.fail("trips")
        await store.deleteTrip(id: "a")
        await provider.release("detail a")
        await slowRefresh.value

        #expect(store.activeTripId == nil)
        #expect(store.activeSnapshot == nil)
    }

    @Test func safeWebURLValidationAllowsOnlyHttpAndHttps() {
        #expect(
            TripDateFormatting.validatedWebURL("https://example.com/item?id=1")
                == "https://example.com/item?id=1"
        )
        #expect(
            TripDateFormatting.validatedWebURL("http://shop.example.org/shirt")
                == "http://shop.example.org/shirt"
        )
        #expect(TripDateFormatting.validatedWebURL("javascript:alert(1)") == nil)
        #expect(TripDateFormatting.validatedWebURL("ftp://example.com/file") == nil)
        #expect(TripDateFormatting.validatedWebURL("https://") == nil)
        #expect(TripDateFormatting.validatedWebURL("   ") == nil)
    }

    @Test func tripDateFormattingBuildsInclusiveLocalDayRanges() {
        #expect(
            TripDateFormatting.eachDay(from: "2027-08-01", to: "2027-08-03")
                == ["2027-08-01", "2027-08-02", "2027-08-03"]
        )
        #expect(TripDateFormatting.eachDay(from: "2027-08-05", to: "2027-08-03").isEmpty)
        #expect(TripDateFormatting.eachDay(from: "not-a-date", to: "2027-08-03").isEmpty)
    }
}

/// Two trips, "a" and "b", with one item each. A held call waits until it is released.
private actor SteppedProvider: TripDataProviding {
    private struct ServerError: Error {}

    private(set) var packedCalls: [String] = []
    private var tripIds = ["a", "b"]
    private var role = TripRole.owner
    private var items: [String: [PackingItemModel]] = [
        "a": [PackingItemModel(id: "a1", tripId: "a", name: "Socks")],
        "b": [PackingItemModel(id: "b1", tripId: "b", name: "Boots")],
    ]
    private var toHold: Set<String> = []
    private var toFail: Set<String> = []
    private var held: [String: CheckedContinuation<Void, any Error>] = [:]
    private var waiting: [String: CheckedContinuation<Void, Never>] = [:]

    func setRole(_ role: TripRole) { self.role = role }
    func removeTrip(_ id: String) { tripIds.removeAll { $0 == id } }
    /// Applies to the next call only.
    func hold(_ call: String) { toHold.insert(call) }
    func fail(_ call: String) { toFail.insert(call) }

    func release(_ call: String, failing: Bool = false) {
        held.removeValue(forKey: call)?.resume(with: failing ? .failure(ServerError()) : .success(()))
    }

    func waitUntilHeld(_ call: String) async {
        guard held[call] == nil else { return }
        await withCheckedContinuation { waiting[call] = $0 }
    }

    private func step(_ call: String) async throws {
        if toFail.remove(call) != nil { throw ServerError() }
        guard toHold.remove(call) != nil else { return }
        try await withCheckedThrowingContinuation { continuation in
            held[call] = continuation
            waiting.removeValue(forKey: call)?.resume()
        }
    }

    private func summary(_ id: String) -> TripSummary {
        TripSummary(id: id, name: id, city: "", startDate: "2027-01-01", endDate: "2027-01-02")
    }

    func fetchTrips() async throws -> [TripSummary] {
        try await step("trips")
        return tripIds.map(summary)
    }

    func fetchTripDetail(tripId: String) async throws -> TripDetailSnapshot {
        let snapshot = TripDetailSnapshot(trip: summary(tripId), currentUserRole: role, items: items[tripId] ?? [])
        try await step("detail \(tripId)")
        return snapshot
    }

    func addPackingItem(tripId: String, draft: PackingItemDraft) async throws -> PackingItemModel {
        try await step("add \(tripId)")
        let item = PackingItemModel(id: "\(tripId)-\(draft.name)", tripId: tripId, name: draft.name)
        items[tripId]?.append(item)
        return item
    }

    func setPackingItemPacked(tripId: String, itemId: String, packed: Bool) async throws {
        try await step("pack \(itemId)")
        packedCalls.append("\(tripId)/\(itemId) \(packed)")
        guard let index = items[tripId]?.firstIndex(where: { $0.id == itemId }) else { throw ServerError() }
        items[tripId]?[index].packed = packed
    }

    func deletePackingItem(tripId: String, itemId: String) { items[tripId]?.removeAll { $0.id == itemId } }

    func deleteTrip(tripId: String) async throws {
        try await step("delete \(tripId)")
        tripIds.removeAll { $0 == tripId }
        items.removeValue(forKey: tripId)
    }

    // Not used by these tests.
    func seedDemoTrip() throws -> TripSummary { throw ServerError() }
    func redeemInvite(code: String) throws -> TripSummary { throw ServerError() }
    func updatePackingItem(tripId: String, itemId: String, draft: PackingItemDraft) throws -> PackingItemModel { throw ServerError() }
    func duplicatePackingItem(tripId: String, itemId: String) throws -> PackingItemModel { throw ServerError() }
}
