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

// MARK: - Observable Screen Coordinator

public enum TripLoadPhase<Value: Equatable>: Equatable {
    case loading
    case loaded(Value)
    case failed(String)
}

/// Shared `@Observable` state store for P0 Trip UI screens (`TripsListView`, `TripHomeView`, `PackingListView`).
///
/// Supports optimistic packing toggles, visible offline/pending/failed sync states,
/// and per-item retry without leaking backend implementation details into SwiftUI views.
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
    private var pendingOperations: [String: Bool] = [:] // itemId -> desired packed state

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

    public func loadTrips() async {
        if trips.isEmpty {
            tripsPhase = .loading
        }
        do {
            let fetched = try await provider.fetchTrips()
            tripsPhase = .loaded(fetched)
            let resolvedId = fetched.first(where: { $0.id == activeTripId })?.id ?? fetched.first?.id
            activeTripId = resolvedId
            if let resolvedId {
                await loadTripDetail(tripId: resolvedId)
            } else {
                detailPhase = .loaded(nil)
            }
        } catch {
            tripsPhase = .failed(error.localizedDescription)
            if activeSnapshot == nil {
                detailPhase = .failed(error.localizedDescription)
            }
        }
    }

    public func selectTrip(id: String) async {
        activeTripId = id
        await loadTripDetail(tripId: id)
    }

    public func loadTripDetail(tripId: String) async {
        if activeSnapshot?.trip.id != tripId {
            detailPhase = .loading
        }
        do {
            let snapshot = try await provider.fetchTripDetail(tripId: tripId)
            detailPhase = .loaded(snapshot)
        } catch {
            detailPhase = .failed(error.localizedDescription)
        }
    }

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
            bannerMessage = (error.localizedDescription, .danger)
            return false
        }
    }

    public func deleteTrip(id: String) async {
        do {
            try await provider.deleteTrip(tripId: id)
            if activeTripId == id {
                activeTripId = nil
            }
            await loadTrips()
        } catch {
            bannerMessage = (error.localizedDescription, .danger)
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
            return error.localizedDescription
        }
    }

    /// Optimistically flips `packed` so checkboxes feel instant, surfacing pending/failed sync state.
    public func togglePacked(itemId: String) async {
        guard var snapshot = activeSnapshot,
              snapshot.currentUserRole.canContribute,
              let idx = snapshot.items.firstIndex(where: { $0.id == itemId })
        else { return }

        let newPacked = !snapshot.items[idx].packed
        snapshot.items[idx].packed = newPacked
        snapshot.precomputedReadiness = nil
        detailPhase = .loaded(snapshot)

        pendingOperations[itemId] = newPacked
        itemSyncStates[itemId] = .pending
        if case .offline = syncState {
            syncState = .offline(pendingCount: pendingOperations.count)
            return
        }
        syncState = .syncing(pendingCount: pendingOperations.count)

        do {
            try await provider.setPackingItemPacked(tripId: snapshot.trip.id, itemId: itemId, packed: newPacked)
            pendingOperations.removeValue(forKey: itemId)
            itemSyncStates[itemId] = .synced
            syncState = pendingOperations.isEmpty ? .synced : .syncing(pendingCount: pendingOperations.count)
        } catch {
            itemSyncStates[itemId] = .failed(error.localizedDescription)
            syncState = .failed(message: "Some packing changes haven’t synced.", pendingCount: pendingOperations.count)
        }
    }

    public func addItem(_ draft: PackingItemDraft) async -> String? {
        guard var snapshot = activeSnapshot else { return "No active trip." }
        do {
            let created = try await provider.addPackingItem(tripId: snapshot.trip.id, draft: draft)
            snapshot.items.append(created)
            snapshot.precomputedReadiness = nil
            detailPhase = .loaded(snapshot)
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    public func updateItem(itemId: String, draft: PackingItemDraft) async -> String? {
        guard var snapshot = activeSnapshot else { return "No active trip." }
        do {
            let updated = try await provider.updatePackingItem(tripId: snapshot.trip.id, itemId: itemId, draft: draft)
            if let idx = snapshot.items.firstIndex(where: { $0.id == itemId }) {
                snapshot.items[idx] = updated
            }
            snapshot.precomputedReadiness = nil
            detailPhase = .loaded(snapshot)
            itemSyncStates[itemId] = .synced
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    public func updateQuantity(itemId: String, qty: Int) async {
        guard let snapshot = activeSnapshot,
              let existing = snapshot.items.first(where: { $0.id == itemId })
        else { return }
        var draft = PackingItemDraft(from: existing)
        draft.qty = max(1, min(qty, 99))
        _ = await updateItem(itemId: itemId, draft: draft)
    }

    public func updateBagStatus(itemId: String, status: BagStatus) async {
        guard let snapshot = activeSnapshot,
              let existing = snapshot.items.first(where: { $0.id == itemId })
        else { return }
        var draft = PackingItemDraft(from: existing)
        draft.status = status
        _ = await updateItem(itemId: itemId, draft: draft)
    }

    public func duplicateItem(itemId: String) async {
        guard var snapshot = activeSnapshot else { return }
        do {
            let copy = try await provider.duplicatePackingItem(tripId: snapshot.trip.id, itemId: itemId)
            snapshot.items.append(copy)
            snapshot.precomputedReadiness = nil
            detailPhase = .loaded(snapshot)
        } catch {
            bannerMessage = (error.localizedDescription, .danger)
        }
    }

    public func deleteItem(itemId: String) async {
        guard var snapshot = activeSnapshot else { return }
        do {
            try await provider.deletePackingItem(tripId: snapshot.trip.id, itemId: itemId)
            snapshot.items.removeAll { $0.id == itemId }
            snapshot.precomputedReadiness = nil
            pendingOperations.removeValue(forKey: itemId)
            itemSyncStates.removeValue(forKey: itemId)
            detailPhase = .loaded(snapshot)
        } catch {
            bannerMessage = (error.localizedDescription, .danger)
        }
    }

    public func retrySync() async {
        guard let tripId = activeSnapshot?.trip.id else {
            await loadTrips()
            return
        }
        syncState = .syncing(pendingCount: pendingOperations.count)
        do {
            for (itemId, packed) in pendingOperations {
                try await provider.setPackingItemPacked(tripId: tripId, itemId: itemId, packed: packed)
                itemSyncStates[itemId] = .synced
            }
            try await provider.retryPendingSync()
            pendingOperations.removeAll()
            syncState = .synced
        } catch {
            syncState = .failed(message: error.localizedDescription, pendingCount: pendingOperations.count)
        }
    }
}
