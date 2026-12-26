import Foundation
import MockPackerCore

// Sheet setup shared by the Group tab and unit tests. The date pickers
// show today until someone changes them, so a new draft must match.

public enum CollaborationSheetDefaults {
    /// Visible labels for `Catalog.TRANSPORTS`. The saved value stays the catalog id.
    public static func transportLabel(_ value: String) -> String {
        switch value {
        case "flight": "Flight"
        case "car": "Drive"
        case "train": "Train"
        case "cruise": "Cruise"
        case "bus": "Bus"
        case "other": "Other"
        default: value.prefix(1).uppercased() + value.dropFirst()
        }
    }

    /// Visible labels for `Catalog.LODGING_TYPES`. The saved value stays the catalog id.
    public static func lodgingLabel(_ value: String) -> String {
        switch value {
        case "hotel": "Hotel"
        case "resort": "Resort"
        case "cruise": "Cruise"
        case "campground": "Campground"
        case "rental": "Rental"
        case "venue": "Venue"
        case "family/friends": "Staying with friends"
        default: value.prefix(1).uppercased() + value.dropFirst()
        }
    }

    /// A creation model whose departure and return already match the dates the pickers show.
    @MainActor
    public static func tripCreationModel(
        trips: any TripCreating,
        today: @escaping () -> Date = Date.init
    ) -> TripCreationModel {
        let model = TripCreationModel(trips: trips, today: today)
        let now = today()
        model.draft.startDate = now
        model.draft.endDate = now
        return model
    }
}
