import Foundation
import Observation
import MockPackerUIStyle

// MARK: - Navigation Seam (Owned by Claude's App Shell / Muse's Group Flows)

/// Route intents emitted by P0 trip screens so the host app owns tab/sheet navigation
/// and Muse owns trip creation, chat import, and group collaboration flows.
public enum TripRouteDestination: Equatable, Hashable, Sendable {
    case home
    case trips
    case newTrip
    case importFromChat
    case packing
    case days
    case dayDetail(date: String)
    case bag
    case shipments
    case group
}

// MARK: - Data Dependency Protocol (Injected by App Composition Root)

/// Dependency-injected data boundary for `MockPackerTripUI`.
///
/// Never imports Supabase or holds credentials; `ios/MockPackerApp` (#20) binds this
/// protocol to Perplexity's `MockPackerData` / offline cache (#22, #21) via `MockPackerContracts` (#14).
public protocol TripDataProviding: Sendable {
    func fetchTrips() async throws -> [TripSummary]
    func fetchTripDetail(tripId: String) async throws -> TripDetailSnapshot
    func seedDemoTrip() async throws -> TripSummary
    func deleteTrip(tripId: String) async throws
    func redeemInvite(code: String) async throws -> TripSummary

    func addPackingItem(tripId: String, draft: PackingItemDraft) async throws -> PackingItemModel
    func updatePackingItem(tripId: String, itemId: String, draft: PackingItemDraft) async throws -> PackingItemModel
    func setPackingItemPacked(tripId: String, itemId: String, packed: Bool) async throws
    func duplicatePackingItem(tripId: String, itemId: String) async throws -> PackingItemModel
    func deletePackingItem(tripId: String, itemId: String) async throws

    /// Optional hook to retry queued offline writes when the user taps Retry.
    func retryPendingSync() async throws
}

public extension TripDataProviding {
    func retryPendingSync() async throws {}
}

/// An error whose message is written for the person using the app. The screens show a
/// general message for any other error, so server details never appear.
public struct TripDataError: Error, Equatable, Sendable {
    public let message: String

    public init(_ message: String) {
        self.message = message
    }

    static func message(for error: any Error) -> String {
        (error as? TripDataError)?.message ?? "Something went wrong. Please try again."
    }
}

// MARK: - Observable Screen Coordinator

public enum TripLoadPhase<Value: Equatable>: Equatable {
    case loading
    case loaded(Value)
    case failed(String)
}

/// Shared `@Observable` state store for P0 Trip UI screens (`TripsListView`, `TripHomeView`, `PackingListView`).
///
/// Every result is applied to the trip it was requested for, and only if that trip is still
/// open, so a slow response can't show one trip's data under another.
@MainActor
@Observable
public final class TripUIStore {
    public private(set) var tripsPhase: TripLoadPhase<[TripSummary]> = .loading
    public private(set) var detailPhase: TripLoadPhase<TripDetailSnapshot?> = .loading
    public var activeTripId: String?
    public var syncState: MPSyncVisualState = .synced
    public private(set) var itemSyncStates: [String: PackingItemSyncState] = [:]
    public var isSeedingDemo = false
    public var bannerMessage: (text: String, tone: MPBannerTone)?

    private let provider: any TripDataProviding
    /// Checkmarks the server hasn't confirmed, by item ID. Each remembers its own trip,
    /// so a retry after switching trips still goes to the right one.
    private var unconfirmed: [String: UnconfirmedCheckmark] = [:]
    /// Only the newest request may change the screen.
    private var tripsRequest = 0
    private var detailRequest = 0
    /// Goes up when an edit is saved, so a fetch that started earlier is known to be old.
    private var savedEdits = 0

    private struct UnconfirmedCheckmark {
        let tripId: String
        var packed: Bool
        var isSending = false
    }

    public init(
        provider: any TripDataProviding,
        initialTrips: TripLoadPhase<[TripSummary]> = .loading,
        initialDetail: TripLoadPhase<TripDetailSnapshot?> = .loading,
        activeTripId: String? = nil,
        syncState: MPSyncVisualState = .synced,
        itemSyncStates: [String: PackingItemSyncState] = [:]
    ) {
        self.provider = provider
        self.tripsPhase = initialTrips
        self.detailPhase = initialDetail
        self.activeTripId = activeTripId
        self.syncState = syncState
        self.itemSyncStates = itemSyncStates
    }

    public var trips: [TripSummary] {
        if case .loaded(let list) = tripsPhase { return list }
        return []
    }

    public var activeSnapshot: TripDetailSnapshot? {
        if case .loaded(let snapshot) = detailPhase { return snapshot }
        return nil
    }

    // MARK: Loading

    public func loadTrips() async {
        tripsRequest += 1
        let request = tripsRequest
        bannerMessage = nil
        if trips.isEmpty {
            tripsPhase = .loading
        }
        do {
            let fetched = try await provider.fetchTrips()
            guard request == tripsRequest else { return }
            tripsPhase = .loaded(fetched)
            // A trip that is gone, or that this person was removed from, can't take its edits.
            for (itemId, checkmark) in unconfirmed where !fetched.contains(where: { $0.id == checkmark.tripId }) {
                unconfirmed[itemId] = nil
                itemSyncStates[itemId] = nil
            }
            updateSyncState()
            let resolvedId = fetched.first(where: { $0.id == activeTripId })?.id ?? fetched.first?.id
            activeTripId = resolvedId
            if let resolvedId {
                await loadTripDetail(tripId: resolvedId)
            } else {
                detailRequest += 1
                detailPhase = .loaded(nil)
            }
        } catch {
            guard request == tripsRequest else { return }
            let message = TripDataError.message(for: error)
            tripsPhase = .failed(message)
            if activeSnapshot == nil {
                detailPhase = .failed(message)
            }
        }
    }

    public func selectTrip(id: String) async {
        activeTripId = id
        await loadTripDetail(tripId: id)
    }

    public func loadTripDetail(tripId: String) async {
        detailRequest += 1
        let request = detailRequest
        if activeSnapshot?.trip.id != tripId {
            detailPhase = .loading
        }
        do {
            var snapshot: TripDetailSnapshot
            var editsBefore: Int
            repeat {
                editsBefore = savedEdits
                snapshot = try await provider.fetchTripDetail(tripId: tripId)
                guard request == detailRequest else { return }
            } while editsBefore != savedEdits
            for index in snapshot.items.indices {
                if let checkmark = unconfirmed[snapshot.items[index].id], checkmark.tripId == tripId {
                    snapshot.items[index].packed = checkmark.packed
                }
            }
            detailPhase = .loaded(snapshot)
        } catch {
            guard request == detailRequest else { return }
            detailPhase = .failed(TripDataError.message(for: error))
        }
    }

    // MARK: Trips

    public func seedDemo() async -> Bool {
        guard !isSeedingDemo else { return false }
        isSeedingDemo = true
        defer { isSeedingDemo = false }
        do {
            let demo = try await provider.seedDemoTrip()
            activeTripId = demo.id
            await loadTrips()
            bannerMessage = ("Demo trip loaded — explore away!", .info)
            return true
        } catch {
            show(error)
            return false
        }
    }

    public func deleteTrip(id: String) async {
        do {
            try await provider.deleteTrip(tripId: id)
            for (itemId, checkmark) in unconfirmed where checkmark.tripId == id {
                unconfirmed[itemId] = nil
                itemSyncStates[itemId] = nil
            }
            updateSyncState()
            if activeTripId == id {
                activeTripId = nil
                detailRequest += 1
                detailPhase = .loaded(nil)
            }
            await loadTrips()
        } catch {
            show(error)
        }
    }

    public func redeemInvite(code: String) async -> String? {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "Enter an invitation code." }
        do {
            let trip = try await provider.redeemInvite(code: trimmed)
            activeTripId = trip.id
            await loadTrips()
            return nil
        } catch {
            return TripDataError.message(for: error)
        }
    }

    // MARK: Checking items off

    /// Flips `packed` right away so checkboxes feel instant, then saves it.
    ///
    /// Not available offline: the change would be lost when the app closes. That needs the
    /// saved queue from #21.
    public func togglePacked(itemId: String) async {
        guard let snapshot = activeSnapshot, snapshot.currentUserRole.canContribute,
              let item = snapshot.items.first(where: { $0.id == itemId })
        else { return }
        if case .offline = syncState {
            bannerMessage = ("You’re offline. Connect to check items off.", .warning)
            return
        }

        let packed = !item.packed
        editItems(of: snapshot.trip.id) { items in
            if let index = items.firstIndex(where: { $0.id == itemId }) { items[index].packed = packed }
        }
        let isSending = unconfirmed[itemId]?.isSending ?? false
        unconfirmed[itemId] = UnconfirmedCheckmark(tripId: snapshot.trip.id, packed: packed, isSending: isSending)
        await sendCheckmark(itemId)
    }

    public func retrySync() async {
        if case .offline = syncState { syncState = .syncing(pendingCount: unconfirmed.count) }
        for itemId in Array(unconfirmed.keys) { await sendCheckmark(itemId) }
        do {
            try await provider.retryPendingSync()
            updateSyncState()
        } catch {
            syncState = .failed(message: TripDataError.message(for: error), pendingCount: unconfirmed.count)
        }
        if activeSnapshot == nil { await loadTrips() }
    }

    /// Sends one item's checkmark. While one request is running, further taps only change
    /// the value, and the loop sends the latest one next. So requests for an item never overlap.
    private func sendCheckmark(_ itemId: String) async {
        guard unconfirmed[itemId]?.isSending == false else { return }
        unconfirmed[itemId]?.isSending = true
        itemSyncStates[itemId] = .pending
        updateSyncState()
        while let checkmark = unconfirmed[itemId] {
            do {
                try await provider.setPackingItemPacked(tripId: checkmark.tripId, itemId: itemId, packed: checkmark.packed)
                savedEdits += 1
                if unconfirmed[itemId]?.packed == checkmark.packed {
                    unconfirmed[itemId] = nil
                    itemSyncStates[itemId] = .synced
                }
            } catch {
                if unconfirmed[itemId] != nil {
                    unconfirmed[itemId]?.isSending = false
                    itemSyncStates[itemId] = .failed(TripDataError.message(for: error))
                }
                break
            }
        }
        updateSyncState()
    }

    private func updateSyncState() {
        let count = unconfirmed.count
        if case .offline = syncState {
            syncState = .offline(pendingCount: count)
        } else if count == 0 {
            syncState = .synced
        } else if unconfirmed.values.contains(where: \.isSending) {
            syncState = .syncing(pendingCount: count)
        } else {
            syncState = .failed(message: "Some packing changes haven’t synced.", pendingCount: count)
        }
    }

    // MARK: Editing items

    public func addItem(_ draft: PackingItemDraft) async -> String? {
        await saveEdit { tripId in
            let created = try await provider.addPackingItem(tripId: tripId, draft: draft)
            return { $0.append(created) }
        }
    }

    public func updateItem(itemId: String, draft: PackingItemDraft) async -> String? {
        await saveEdit { tripId in
            let updated = try await provider.updatePackingItem(tripId: tripId, itemId: itemId, draft: draft)
            return { [unconfirmed] items in
                guard let index = items.firstIndex(where: { $0.id == itemId }) else { return }
                items[index] = updated
                if let checkmark = unconfirmed[itemId], checkmark.tripId == tripId {
                    items[index].packed = checkmark.packed
                }
            }
        }
    }

    public func updateQuantity(itemId: String, qty: Int) async {
        await changeItem(itemId) { $0.qty = max(1, min(qty, 99)) }
    }

    public func updateBagStatus(itemId: String, status: BagStatus) async {
        await changeItem(itemId) { $0.status = status }
    }

    private func changeItem(_ itemId: String, _ change: (inout PackingItemDraft) -> Void) async {
        guard let existing = activeSnapshot?.items.first(where: { $0.id == itemId }) else { return }
        var draft = PackingItemDraft(from: existing)
        change(&draft)
        if let message = await updateItem(itemId: itemId, draft: draft) { bannerMessage = (message, .danger) }
    }

    public func duplicateItem(itemId: String) async {
        let message = await saveEdit { tripId in
            let copy = try await provider.duplicatePackingItem(tripId: tripId, itemId: itemId)
            return { $0.append(copy) }
        }
        if let message { bannerMessage = (message, .danger) }
    }

    public func deleteItem(itemId: String) async {
        let message = await saveEdit { tripId in
            try await provider.deletePackingItem(tripId: tripId, itemId: itemId)
            if unconfirmed[itemId]?.tripId == tripId {
                unconfirmed[itemId] = nil
                itemSyncStates[itemId] = nil
                updateSyncState()
            }
            return { $0.removeAll { $0.id == itemId } }
        }
        if let message { bannerMessage = (message, .danger) }
    }

    /// Saves an edit, then applies it to the list as it is now. Returns a message if it failed.
    private func saveEdit(
        _ save: (_ tripId: String) async throws -> (inout [PackingItemModel]) -> Void
    ) async -> String? {
        guard let snapshot = activeSnapshot else { return "No active trip." }
        guard snapshot.currentUserRole.canContribute else { return "Viewers can’t change the packing list." }
        bannerMessage = nil
        do {
            let apply = try await save(snapshot.trip.id)
            savedEdits += 1
            editItems(of: snapshot.trip.id, apply)
            return nil
        } catch {
            return TripDataError.message(for: error)
        }
    }

    /// Does nothing when another trip is open by now.
    private func editItems(of tripId: String, _ change: (inout [PackingItemModel]) -> Void) {
        guard var snapshot = activeSnapshot, snapshot.trip.id == tripId else { return }
        change(&snapshot.items)
        detailPhase = .loaded(snapshot)
    }

    private func show(_ error: any Error) {
        bannerMessage = (TripDataError.message(for: error), .danger)
    }
}
