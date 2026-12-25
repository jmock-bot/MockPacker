import SwiftUI
import MockPackerUIStyle

/// P0 Screen: Trips list, active trip selector, demo trip seeder, invite code redemption, and delete confirmation.
///
/// Mirrors `src/pages/TripsPage.tsx` using native SwiftUI navigation, sheets, and confirmation dialogs.
/// Trip creation (`newTrip`) and chat import (`importFromChat`) are delegated via `onNavigate`
/// so Muse (#19) and Claude (#20) own those flows.
public struct TripsListView: View {
    @Bindable private var store: TripUIStore
    private let onNavigate: (TripRouteDestination) -> Void

    @State private var joinCode = ""
    @State private var joining = false
    @State private var joinFeedback: (text: String, tone: MPBannerTone)?
    @State private var tripPendingDeletion: TripSummary?

    public init(
        store: TripUIStore,
        onNavigate: @escaping (TripRouteDestination) -> Void = { _ in }
    ) {
        self.store = store
        self.onNavigate = onNavigate
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MPSpacing.planeGap) {
                if store.syncState.isVisible {
                    MPSyncStatusBanner(state: store.syncState) {
                        Task { await store.retrySync() }
                    }
                }

                if let banner = store.bannerMessage {
                    MPWarningBanner(banner.text, tone: banner.tone)
                }

                switch store.tripsPhase {
                case .loading:
                    MPSkeletonListView(label: "Loading trips", cardCount: 3)

                case .failed(let message):
                    MPWarningBanner(
                        message,
                        tone: .danger,
                        actionTitle: "Retry"
                    ) {
                        Task { await store.loadTrips() }
                    }
                    joinByCodeCard

                case .loaded(let trips):
                    heroHeader(trips: trips)
                    chatImportPromoButton
                    if trips.isEmpty {
                        noTripsEmptyState
                    } else {
                        tripsCardsList(trips: trips)
                    }
                    joinByCodeCard
                }
            }
            .padding(.horizontal, MPSpacing.gutter)
            .padding(.vertical, MPSpacing.md)
            .mpTabBarScrollClearance()
        }
        .mpClearFloatingTabBar()
        .mpCanvasBackground()
        .navigationTitle("Trips")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .refreshable {
            await store.loadTrips()
        }
        .confirmationDialog(
            "Delete “\(tripPendingDeletion?.name ?? "")”?",
            isPresented: Binding(
                get: { tripPendingDeletion != nil },
                set: { if !$0 { tripPendingDeletion = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete trip", role: .destructive) {
                if let target = tripPendingDeletion {
                    tripPendingDeletion = nil
                    Task { await store.deleteTrip(id: target.id) }
                }
            }
            Button("Cancel", role: .cancel) {
                tripPendingDeletion = nil
            }
        } message: {
            Text("This permanently removes the trip, its packing lists, photos, comments, and shipments for everyone in the group. This cannot be undone.")
        }
    }

    // MARK: - Sections

    private func heroHeader(trips: [TripSummary]) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .bottom, spacing: MPSpacing.sm) {
                heroTitleBlock(trips: trips)
                Spacer(minLength: MPSpacing.xs)
                planTripButton
            }
            VStack(alignment: .leading, spacing: MPSpacing.sm) {
                heroTitleBlock(trips: trips)
                planTripButton
            }
        }
        .padding(.top, MPSpacing.xs)
    }

    private func heroTitleBlock(trips: [TripSummary]) -> some View {
        let activeName = trips.first(where: { $0.id == store.activeTripId })?.name
        return VStack(alignment: .leading, spacing: MPSpacing.xxs) {
            Text(activeName.map { "Trips · Active: \($0)" } ?? "Trips")
                .mpFont(.label)
                .foregroundStyle(MPColors.ink)
                .fixedSize(horizontal: false, vertical: true)

            HStack(alignment: .firstTextBaseline, spacing: MPSpacing.xs) {
                Text("\(trips.count)")
                    .mpFont(.display, monospacedDigits: true)
                    .foregroundStyle(MPColors.ink)
                Text(trips.count == 1 ? "trip" : "trips")
                    .mpFont(.body, weight: .semibold)
                    .foregroundStyle(MPColors.inkSoft)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var planTripButton: some View {
        MPButton("Plan a Trip", systemImage: "plus", variant: .primary, size: .md) {
            onNavigate(.newTrip)
        }
    }

    private var chatImportPromoButton: some View {
        Button {
            onNavigate(.importFromChat)
        } label: {
            HStack(spacing: MPSpacing.sm) {
                Image(systemName: "bubble.left.and.bubble.right")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(MPColors.inkSoft)
                    .accessibilityHidden(true)

                Text("Or create a trip from a group chat")
                    .mpFont(.body, weight: .semibold)
                    .foregroundStyle(MPColors.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(MPColors.accent)
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(MPCardButtonStyle())
    }

    private var noTripsEmptyState: some View {
        MPEmptyStateView(
            systemImage: "suitcase",
            title: "No trips yet",
            message: "Plan your first trip, join one with an invitation code, or explore the demo."
        ) {
            MPButton(
                "Load a demo trip",
                systemImage: "sparkles",
                variant: .secondary,
                isLoading: store.isSeedingDemo
            ) {
                Task {
                    if await store.seedDemo() {
                        onNavigate(.home)
                    }
                }
            }
        }
    }

    private func tripsCardsList(trips: [TripSummary]) -> some View {
        VStack(spacing: MPSpacing.sm) {
            ForEach(trips) { trip in
                tripRowCard(trip)
            }
        }
    }

    private func tripRowCard(_ trip: TripSummary) -> some View {
        let isActive = store.activeTripId == trip.id
        let daysAway = TripDateFormatting.daysUntil(trip.startDate)

        return MPCard {
            VStack(alignment: .leading, spacing: MPSpacing.xxs) {
                HStack(alignment: .center, spacing: MPSpacing.xs) {
                    Image(systemName: trip.tripType.systemImage)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(MPColors.inkSoft)
                        .accessibilityHidden(true)

                    Text(trip.name)
                        .mpFont(.body, weight: .bold)
                        .foregroundStyle(MPColors.ink)
                        .fixedSize(horizontal: false, vertical: true)

                    if trip.isDemo {
                        MPChip("Demo", tone: .info)
                    }
                }

                if !trip.locationLabel.isEmpty {
                    Text(trip.locationLabel)
                        .mpFont(.body)
                        .foregroundStyle(MPColors.inkSoft)
                }

                HStack(spacing: MPSpacing.xs) {
                    Text(TripDateFormatting.dateRange(start: trip.startDate, end: trip.endDate))
                        .mpFont(.caption)
                        .foregroundStyle(MPColors.inkSoft)

                    if let daysAway, daysAway >= 0 {
                        Text(daysAway == 0 ? "Today" : "in \(daysAway)d")
                            .mpFont(.caption, weight: .bold, monospacedDigits: true)
                            .foregroundStyle(MPColors.ink)
                    }
                }
            }

            HStack(spacing: MPSpacing.xs) {
                if isActive {
                    MPChip("Active trip", tone: .success, systemImage: "checkmark")
                } else {
                    MPButton("Open", variant: .secondary, size: .sm) {
                        Task {
                            await store.selectTrip(id: trip.id)
                            onNavigate(.home)
                        }
                    }
                }

                Spacer(minLength: MPSpacing.xs)

                Button(role: .destructive) {
                    tripPendingDeletion = trip
                } label: {
                    Text("Delete")
                        .mpFont(.label)
                        .foregroundStyle(MPColors.danger)
                        .frame(minWidth: MPSpacing.minTouchTarget, minHeight: MPSpacing.minTouchTarget)
                        .padding(.horizontal, MPSpacing.sm)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Delete \(trip.name)")
            }
            .padding(.top, MPSpacing.xxs)
        }
    }

    private var joinByCodeCard: some View {
        MPCard {
            MPSectionHeader("Join a trip with a code")

            ViewThatFits(in: .horizontal) {
                HStack(spacing: MPSpacing.xs) {
                    joinCodeField
                    joinSubmitButton
                }
                VStack(alignment: .leading, spacing: MPSpacing.xs) {
                    joinCodeField
                    joinSubmitButton
                }
            }

            if let joinFeedback {
                MPWarningBanner(joinFeedback.text, tone: joinFeedback.tone)
            }

            Text("Or tap the invitation link your organizer shared to jump straight into the trip.")
                .mpFont(.caption)
                .foregroundStyle(MPColors.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var joinCodeField: some View {
        let shape = RoundedRectangle(cornerRadius: MPRadius.md, style: .continuous)
        return TextField(text: $joinCode, axis: .vertical) {
            Text("Paste invitation code")
                .font(.body)
                .foregroundStyle(MPColors.ink)
        }
            .font(.body)
            .foregroundStyle(MPColors.ink)
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            .autocorrectionDisabled()
            #if os(iOS)
            .textInputAutocapitalization(.never)
            #endif
            .padding(.horizontal, MPSpacing.sm)
            .frame(minHeight: MPSpacing.minTouchTarget)
            .background(shape.fill(MPColors.surface))
            .overlay(shape.strokeBorder(MPColors.borderControl, lineWidth: 1))
            .accessibilityLabel("Paste invitation code")
    }

    private var joinSubmitButton: some View {
        MPButton("Join", variant: .primary, size: .md, isLoading: joining) {
            Task { await submitJoinCode() }
        }
        .disabled(joinCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || joining)
    }

    private func submitJoinCode() async {
        joining = true
        joinFeedback = nil
        let errorMessage = await store.redeemInvite(code: joinCode)
        joining = false
        if let errorMessage {
            joinFeedback = (errorMessage, .danger)
        } else {
            joinCode = ""
            joinFeedback = ("You joined the trip!", .info)
            onNavigate(.home)
        }
    }
}

// MARK: - Previews

#Preview("Trips — Populated (Light)") {
    NavigationStack {
        TripsListView(store: TripUIPreviewStores.populated())
    }
    .preferredColorScheme(.light)
}

#Preview("Trips — Dark & Offline") {
    NavigationStack {
        TripsListView(store: TripUIPreviewStores.populated(syncState: .offline(pendingCount: 2)))
    }
    .preferredColorScheme(.dark)
}

#Preview("Trips — No Trips Yet") {
    NavigationStack {
        TripsListView(store: TripUIPreviewStores.noTrips())
    }
}

#Preview("Trips — Loading") {
    NavigationStack {
        TripsListView(store: TripUIPreviewStores.loading())
    }
}

#Preview("Trips — Failure") {
    NavigationStack {
        TripsListView(store: TripUIPreviewStores.failed())
    }
}

#Preview("Trips — Accessibility XXXL") {
    NavigationStack {
        TripsListView(store: TripUIPreviewStores.populated())
    }
    .environment(\.dynamicTypeSize, .accessibility3)
}
