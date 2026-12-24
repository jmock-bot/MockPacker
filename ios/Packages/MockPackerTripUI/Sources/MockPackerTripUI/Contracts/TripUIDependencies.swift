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
/// Concurrency & synchronization guarantees:
/// - `loadTrips()` and `loadTripDetail(tripId:)` guard both success and error paths with
///   monotonic request generations and `activeTripId` checks so out-of-order responses from
///   an earlier trip never overwrite the currently selected trip.
/// - Item mutations (`add`, `update`, `duplicate`, `delete`) apply deltas to the current
///   matching `activeSnapshot` after `await`, never republishing a stale pre-await copy.
/// - Pending toggle operations are keyed by `(tripId, itemId)` and tagged with a unique
///   `operationId`. Retries only send operations for their originating `tripId` and only
///   acknowledge matching `operationId`s so edits queued during an in-flight request or
///   retry are never erased.
@MainActor
@Observable
public final class TripUIStore {
    private struct PendingKey: Hashable, Sendable {
        let tripId: String
        let itemId: String
    }

    private struct PendingToggleOperation: Sendable {
        let operationId: UUID
        let tripId: String
        let itemId: String
        let packed: Bool
    }

    public private(set) var tripsPhase: TripLoadPhase<[TripSummary]> = .loading
    public private(set) var detailPhase: TripLoadPhase<TripDetailSnapshot?> = .loading
    public var activeTripId: String?
    public var syncState: MPSyncVisualState = .synced
    public private(set) var itemSyncStates: [String: PackingItemSyncState] = [:]
    public var isSeedingDemo = false
    public var bannerMessage: (text: String, tone: MPBannerTone)?

    private let provider: any TripDataProviding
    private var tripsGeneration: UInt64 = 0
    private var detailGeneration: UInt64 = 0
    private var pendingOperations: [PendingKey: PendingToggleOperation] = [:]
    private var syncStatesByTrip: [String: [String: PackingItemSyncState]] = [:]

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
        if let activeTripId, !itemSyncStates.isEmpty {
            self.syncStatesByTrip[activeTripId] = itemSyncStates
        }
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
        tripsGeneration &+= 1
        let gen = tripsGeneration
        if trips.isEmpty {
            tripsPhase = .loading
        }
        do {
            let fetched = try await provider.fetchTrips()
            guard gen == tripsGeneration else { return }
            tripsPhase = .loaded(fetched)
            let resolvedId = fetched.first(where: { $0.id == activeTripId })?.id ?? fetched.first?.id
            activeTripId = resolvedId
            refreshVisibleSyncState()
            if let resolvedId {
                await loadTripDetail(tripId: resolvedId)
            } else {
                detailGeneration &+= 1
                detailPhase = .loaded(nil)
            }
        } catch {
            guard gen == tripsGeneration else { return }
            tripsPhase = .failed(error.localizedDescription)
            if activeSnapshot == nil {
                detailPhase = .failed(error.localizedDescription)
            }
        }
    }

    public func selectTrip(id: String) async {
        activeTripId = id
        refreshVisibleSyncState()
        await loadTripDetail(tripId: id)
    }

    public func loadTripDetail(tripId: String) async {
        detailGeneration &+= 1
        let gen = detailGeneration
        if activeSnapshot?.trip.id != tripId {
            detailPhase = .loading
        }
        do {
            var snapshot = try await provider.fetchTripDetail(tripId: tripId)
            guard gen == detailGeneration, activeTripId == tripId else { return }
            // Preserve any unacknowledged local toggle overlays for this exact trip.
            applyPendingOverlays(to: &snapshot)
            detailPhase = .loaded(snapshot)
            refreshVisibleSyncState()
        } catch {
            guard gen == detailGeneration, activeTripId == tripId else { return }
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
            clearSyncState(for: id)
            if activeTripId == id {
                activeTripId = nil
                detailGeneration &+= 1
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

    /// Optimistically flips `packed` so checkboxes feel instant, tracking the operation by
    /// `(tripId, itemId)` and a unique `operationId` so overlapping toggles or trip switches
    /// never cross-contaminate or erase newer local intent.
    public func togglePacked(itemId: String) async {
        guard var snapshot = activeSnapshot,
              snapshot.currentUserRole.canContribute,
              let idx = snapshot.items.firstIndex(where: { $0.id == itemId })
        else { return }

        let tripId = snapshot.trip.id
        let newPacked = !snapshot.items[idx].packed
        snapshot.items[idx].packed = newPacked
        snapshot.precomputedReadiness = nil
        detailPhase = .loaded(snapshot)

        let key = PendingKey(tripId: tripId, itemId: itemId)
        let op = PendingToggleOperation(
            operationId: UUID(),
            tripId: tripId,
            itemId: itemId,
            packed: newPacked
        )
        pendingOperations[key] = op
        setItemSyncState(.pending, tripId: tripId, itemId: itemId)

        if case .offline = syncState {
            recomputeBannerSyncState(isOffline: true)
            return
        }
        recomputeBannerSyncState(inFlight: true)

        do {
            try await provider.setPackingItemPacked(tripId: op.tripId, itemId: op.itemId, packed: op.packed)
            if pendingOperations[key]?.operationId == op.operationId {
                pendingOperations.removeValue(forKey: key)
                setItemSyncState(.synced, tripId: op.tripId, itemId: op.itemId)
            }
            recomputeBannerSyncState()
        } catch {
            if pendingOperations[key]?.operationId == op.operationId {
                setItemSyncState(.failed(error.localizedDescription), tripId: op.tripId, itemId: op.itemId)
            }
            recomputeBannerSyncState(lastError: "Some packing changes haven’t synced.")
        }
    }

    public func addItem(_ draft: PackingItemDraft) async -> String? {
        guard let tripId = activeSnapshot?.trip.id else { return "No active trip." }
        do {
            let created = try await provider.addPackingItem(tripId: tripId, draft: draft)
            mutateCurrentSnapshot(matchingTripId: tripId) { current in
                if !current.items.contains(where: { $0.id == created.id }) {
                    current.items.append(created)
                }
            }
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    public func updateItem(itemId: String, draft: PackingItemDraft) async -> String? {
        guard let tripId = activeSnapshot?.trip.id else { return "No active trip." }
        do {
            let updated = try await provider.updatePackingItem(tripId: tripId, itemId: itemId, draft: draft)
            mutateCurrentSnapshot(matchingTripId: tripId) { current in
                if let idx = current.items.firstIndex(where: { $0.id == itemId }) {
                    var merged = updated
                    if let pending = pendingOperations[PendingKey(tripId: tripId, itemId: itemId)] {
                        merged.packed = pending.packed
                    }
                    current.items[idx] = merged
                }
            }
            if pendingOperations[PendingKey(tripId: tripId, itemId: itemId)] == nil {
                setItemSyncState(.synced, tripId: tripId, itemId: itemId)
            }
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
        guard let tripId = activeSnapshot?.trip.id else { return }
        do {
            let copy = try await provider.duplicatePackingItem(tripId: tripId, itemId: itemId)
            mutateCurrentSnapshot(matchingTripId: tripId) { current in
                if !current.items.contains(where: { $0.id == copy.id }) {
                    current.items.append(copy)
                }
            }
        } catch {
            bannerMessage = (error.localizedDescription, .danger)
        }
    }

    public func deleteItem(itemId: String) async {
        guard let tripId = activeSnapshot?.trip.id else { return }
        do {
            try await provider.deletePackingItem(tripId: tripId, itemId: itemId)
            let key = PendingKey(tripId: tripId, itemId: itemId)
            pendingOperations.removeValue(forKey: key)
            removeItemSyncState(tripId: tripId, itemId: itemId)
            mutateCurrentSnapshot(matchingTripId: tripId) { current in
                current.items.removeAll { $0.id == itemId }
            }
            recomputeBannerSyncState()
        } catch {
            bannerMessage = (error.localizedDescription, .danger)
        }
    }

    /// Retries pending toggle operations for the active trip using each operation's
    /// originating `tripId` and acknowledging only the exact `operationId` that succeeded.
    public func retrySync() async {
        guard let tripId = activeSnapshot?.trip.id else {
            await loadTrips()
            return
        }
        let batch = pendingOperations.values.filter { $0.tripId == tripId }
        for op in batch {
            setItemSyncState(.pending, tripId: op.tripId, itemId: op.itemId)
        }
        recomputeBannerSyncState(inFlight: !batch.isEmpty)

        var firstError: String?
        for op in batch {
            let key = PendingKey(tripId: op.tripId, itemId: op.itemId)
            do {
                try await provider.setPackingItemPacked(
                    tripId: op.tripId,
                    itemId: op.itemId,
                    packed: op.packed
                )
                if pendingOperations[key]?.operationId == op.operationId {
                    pendingOperations.removeValue(forKey: key)
                    setItemSyncState(.synced, tripId: op.tripId, itemId: op.itemId)
                }
            } catch {
                if pendingOperations[key]?.operationId == op.operationId {
                    setItemSyncState(.failed(error.localizedDescription), tripId: op.tripId, itemId: op.itemId)
                }
                if firstError == nil { firstError = error.localizedDescription }
            }
        }

        if firstError == nil {
            do {
                try await provider.retryPendingSync()
            } catch {
                firstError = error.localizedDescription
            }
        }

        recomputeBannerSyncState(lastError: firstError)
    }

    // MARK: - Scoped State Helpers

    private func mutateCurrentSnapshot(
        matchingTripId tripId: String,
        _ mutate: (inout TripDetailSnapshot) -> Void
    ) {
        guard var current = activeSnapshot, current.trip.id == tripId else { return }
        mutate(&current)
        current.precomputedReadiness = nil
        detailPhase = .loaded(current)
    }

    private func applyPendingOverlays(to snapshot: inout TripDetailSnapshot) {
        let tripOps = pendingOperations.values.filter { $0.tripId == snapshot.trip.id }
        guard !tripOps.isEmpty else { return }
        for op in tripOps {
            if let idx = snapshot.items.firstIndex(where: { $0.id == op.itemId }) {
                snapshot.items[idx].packed = op.packed
            }
        }
        snapshot.precomputedReadiness = nil
    }

    private func setItemSyncState(_ state: PackingItemSyncState, tripId: String, itemId: String) {
        var map = syncStatesByTrip[tripId] ?? [:]
        map[itemId] = state
        syncStatesByTrip[tripId] = map
        if activeTripId == tripId {
            itemSyncStates = map
        }
    }

    private func removeItemSyncState(tripId: String, itemId: String) {
        syncStatesByTrip[tripId]?.removeValue(forKey: itemId)
        if activeTripId == tripId {
            itemSyncStates = syncStatesByTrip[tripId] ?? [:]
        }
    }

    private func clearSyncState(for tripId: String) {
        pendingOperations = pendingOperations.filter { $0.key.tripId != tripId }
        syncStatesByTrip.removeValue(forKey: tripId)
        if activeTripId == tripId {
            itemSyncStates = [:]
        }
    }

    private func refreshVisibleSyncState() {
        if let tripId = activeTripId {
            itemSyncStates = syncStatesByTrip[tripId] ?? [:]
        } else {
            itemSyncStates = [:]
        }
        recomputeBannerSyncState()
    }

    private func pendingCount(for tripId: String?) -> Int {
        guard let tripId else { return 0 }
        return pendingOperations.values.filter { $0.tripId == tripId }.count
    }

    private func firstFailureMessage(for tripId: String?) -> String? {
        guard let tripId, let states = syncStatesByTrip[tripId] else { return nil }
        for state in states.values {
            if case .failed(let message) = state { return message }
        }
        return nil
    }

    private func recomputeBannerSyncState(
        isOffline: Bool = false,
        inFlight: Bool = false,
        lastError: String? = nil
    ) {
        let count = pendingCount(for: activeTripId)
        if isOffline {
            syncState = .offline(pendingCount: count)
            return
        }
        if case .offline = syncState, !inFlight, lastError == nil {
            syncState = .offline(pendingCount: count)
            return
        }
        if let errorText = lastError ?? firstFailureMessage(for: activeTripId) {
            syncState = .failed(message: errorText, pendingCount: count)
        } else if inFlight || count > 0 {
            syncState = .syncing(pendingCount: count)
        } else {
            syncState = .synced
        }
    }
}
