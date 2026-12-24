import Foundation
import MockPackerCollaborationUI
import MockPackerContracts
import MockPackerShell
import MockPackerTripUI
import Observation

/// Everything the trip screens share for one signed-in person. Signing out discards it.
@MainActor @Observable
final class TripSession {
    let store: TripUIStore
    @ObservationIgnored private(set) var collaboration: CollaborationServices!
    /// A trip that was just created or joined and should open next.
    private var newTripID: String?

    init(user: SignedInUser, backend: TripBackend) {
        store = TripUIStore(provider: TripDataAdapter(user: user, backend: backend))
        collaboration = CollaborationAdapter(user: user, backend: backend) { [weak self] id in
            await self?.added(id)
        }.services
    }

    /// Switches to the new trip. Call once its screen has closed, because switching
    /// rebuilds the screens underneath. Returns whether there was one.
    @discardableResult
    func openNewTrip() async -> Bool {
        guard let id = newTripID else { return false }
        newTripID = nil
        await store.selectTrip(id: id)
        return true
    }

    private func added(_ id: UUID) async {
        newTripID = id.uuidString
        await store.loadTrips()
    }
}
