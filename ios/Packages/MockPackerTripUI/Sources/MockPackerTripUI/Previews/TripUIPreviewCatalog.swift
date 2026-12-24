import SwiftUI
import MockPackerUIStyle

/// Interactive multi-tab P0 preview shell for Xcode Previews / Mac visual inspection.
/// Demonstrates `TripHomeView`, `PackingListView`, and `TripsListView` sharing one DI `TripUIStore`.
///
/// NOTE: Production tab routing belongs to `ios/MockPackerApp` (#20, Claude).
/// This view exists strictly for isolated package previewing.
private struct TripUIP0PreviewHost: View {
    @State private var store: TripUIStore
    @State private var selectedTab = 0

    init(store: TripUIStore) {
        _store = State(initialValue: store)
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                TripHomeView(store: store, onNavigate: handleRoute)
            }
            .tabItem { Label("Home", systemImage: "house") }
            .tag(0)

            NavigationStack {
                PackingListView(store: store, onNavigate: handleRoute)
            }
            .tabItem { Label("Packing", systemImage: "checklist") }
            .tag(1)

            NavigationStack {
                TripsListView(store: store, onNavigate: handleRoute)
            }
            .tabItem { Label("Trips", systemImage: "suitcase") }
            .tag(2)
        }
        .tint(MPColors.accent)
    }

    private func handleRoute(_ destination: TripRouteDestination) {
        switch destination {
        case .home: selectedTab = 0
        case .packing: selectedTab = 1
        case .trips: selectedTab = 2
        default: break
        }
    }
}

#Preview("P0 Interactive Flow — Light") {
    TripUIP0PreviewHost(store: TripUIPreviewStores.populated())
        .preferredColorScheme(.light)
}

#Preview("P0 Interactive Flow — Dark") {
    TripUIP0PreviewHost(store: TripUIPreviewStores.populated())
        .preferredColorScheme(.dark)
}

#Preview("P0 Interactive Flow — Offline + Pending") {
    TripUIP0PreviewHost(
        store: TripUIPreviewStores.populated(
            syncState: .offline(pendingCount: 2),
            itemSyncStates: ["i-board": .pending, "i-linen": .pending]
        )
    )
}

#Preview("P0 Interactive Flow — No Trips Onboarding") {
    TripUIP0PreviewHost(store: TripUIPreviewStores.noTrips())
}

#Preview("P0 Interactive Flow — Accessibility XXXL") {
    TripUIP0PreviewHost(store: TripUIPreviewStores.populated())
        .environment(\.dynamicTypeSize, .accessibility3)
}
