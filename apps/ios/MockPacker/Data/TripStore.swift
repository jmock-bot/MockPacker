import MockPackerCore
import Observation

/// Holds the sample trip in memory.
///
/// There is no Supabase client yet. Sign-in and a staging project come first,
/// and this app must not be pointed at the production project before then.
@MainActor @Observable
final class TripStore {
    private(set) var data = TripData.sample(today: .today())

    var readiness: Readiness {
        Readiness(
            today: .today(), trip: data.trip, items: data.items, shipments: data.shipments, outfits: data.outfits,
            themes: data.themes, activities: data.activities, members: data.members
        )
    }

    /// Sets a value instead of toggling, so repeating it is harmless once this syncs.
    func setPacked(_ packed: Bool, for id: PackingItem.ID) {
        guard let index = data.items.firstIndex(where: { $0.id == id }) else { return }
        data.items[index].packed = packed
    }
}
