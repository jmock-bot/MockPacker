import SwiftUI
import MockPackerUIStyle

/// P0 Screen: Countdown & Trip Readiness dashboard, mirroring `src/pages/HomePage.tsx`.
///
/// Follows MockPacker's three-plane hierarchy:
/// - Plane 1: Fixed warm gradient canvas (`MPCanvasBackground`)
/// - Plane 2a: Dominant countdown numeral set directly on the canvas (no card)
/// - Plane 2b: Lifted translucent Readiness card + alerts, recommended actions,
///   per-traveler progress, weather snapshot, and quiet secondary sections
public struct TripHomeView: View {
    @Bindable private var store: TripUIStore
    private let onNavigate: (TripRouteDestination) -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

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

                switch store.detailPhase {
                case .loading:
                    MPSkeletonHomeView()

                case .failed(let message):
                    MPWarningBanner(message, tone: .danger, actionTitle: "Retry") {
                        Task { await store.loadTrips() }
                    }

                case .loaded(nil):
                    noActiveTripEmptyState

                case .loaded(let snapshot?):
                    dashboardContent(snapshot: snapshot)
                }
            }
            .padding(.horizontal, MPSpacing.gutter)
            .padding(.vertical, MPSpacing.md)
            .mpTabBarScrollClearance()
        }
        .mpClearFloatingTabBar()
        .mpCanvasBackground()
        .navigationTitle("Home")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .refreshable {
            await store.loadTrips()
        }
    }

    // MARK: - Empty / No Active Trip

    private var noActiveTripEmptyState: some View {
        MPEmptyStateView(
            systemImage: "safari",
            title: "Plan a group trip",
            message: "MockPacker turns your group trip into shared packing lists, daily outfit plans, shipment tracking, and a Trip Readiness score — so nothing gets left behind."
        ) {
            VStack(spacing: MPSpacing.xs) {
                MPButton("Plan a Trip", systemImage: "plus", variant: .primary, fullWidth: true) {
                    onNavigate(.newTrip)
                }
                MPButton(
                    "Load a demo trip",
                    systemImage: "sparkles",
                    variant: .secondary,
                    fullWidth: true,
                    isLoading: store.isSeedingDemo
                ) {
                    Task { _ = await store.seedDemo() }
                }
            }
            .frame(maxWidth: 280)
        }
    }

    // MARK: - Active Dashboard

    @ViewBuilder
    private func dashboardContent(snapshot: TripDetailSnapshot) -> some View {
        let trip = snapshot.trip
        let readiness = snapshot.readiness
        let suggestions = recommendedActions(for: snapshot)
        let undelivered = snapshot.shipments.filter { !$0.status.isDelivered }
        let problemShipments = snapshot.shipments.filter(\.status.isProblem)

        if trip.isDemo {
            MPWarningBanner(
                "Demo trip — sample data so you can explore. Delete it anytime from Trips.",
                tone: .info,
                systemImage: "sparkles"
            )
        }

        // Plane 2a: Dominant countdown hero set directly on the warm canvas.
        countdownHero(trip: trip)

        // Plane 2b: Lifted Trip Readiness card.
        readinessCard(readiness: readiness)

        // Chat-import promo card (delegates to Muse #19).
        chatImportBanner

        // Actionable alerts.
        if !readiness.alerts.isEmpty {
            VStack(spacing: MPSpacing.xs) {
                ForEach(readiness.alerts) { alert in
                    MPWarningBanner(alert.text, tone: alert.tone)
                }
            }
        }

        // Suggested actions (up to 4, prioritized).
        if !suggestions.isEmpty {
            VStack(alignment: .leading, spacing: MPSpacing.xs) {
                MPSectionHeader("Today’s recommended actions")
                    .padding(.vertical, MPSpacing.xs)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(MPColors.canvasBase)
                ForEach(suggestions.prefix(4)) { suggestion in
                    Button {
                        onNavigate(suggestion.destination)
                    } label: {
                        HStack(spacing: MPSpacing.sm) {
                            Image(systemName: suggestion.systemImage)
                                .font(.body.weight(.semibold))
                                .foregroundStyle(MPColors.accent)
                                .accessibilityHidden(true)

                            Text(suggestion.title)
                                .mpFont(.body, weight: .medium)
                                .foregroundStyle(MPColors.ink)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(MPColors.inkSoft)
                                .accessibilityHidden(true)
                        }
                    }
                    .buttonStyle(MPCardButtonStyle())
                }
            }
        }

        // Per-traveler packing progress.
        perTravelerCard(readiness: readiness)

        // Compact weather snapshot (honest unavailable state when forecast is missing).
        weatherPreviewCard(trip: trip, weather: snapshot.weather)

        // Deliveries on the way (quiet hairline section).
        if !undelivered.isEmpty {
            MPCard(quiet: true) {
                MPSectionHeader("Deliveries on the way", actionTitle: "All shipments →") {
                    onNavigate(.shipments)
                }
                deliveriesSummaryText(undeliveredCount: undelivered.count, problemCount: problemShipments.count)
            }
        }

        // Recent group activity (quiet hairline section).
        MPCard(quiet: true) {
            MPSectionHeader("Recent group activity")
            if snapshot.feed.isEmpty {
                Text("Activity from your travel group will show up here.")
                    .mpFont(.body)
                    .foregroundStyle(MPColors.inkSoft)
            } else {
                VStack(alignment: .leading, spacing: MPSpacing.sm) {
                    ForEach(snapshot.feed.prefix(8)) { entry in
                        HStack(alignment: .top, spacing: MPSpacing.sm) {
                            Image(systemName: entry.systemImage)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(MPColors.inkSoft)
                                .padding(.top, 3)
                                .accessibilityHidden(true)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(Text(entry.actorName).bold()) \(entry.message)")
                                    .mpFont(.body)
                                    .foregroundStyle(MPColors.ink)
                                Text(TripDateFormatting.relativeTime(from: entry.createdAt))
                                    .mpFont(.caption)
                                    .foregroundStyle(MPColors.ink)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
        }

        // Footer switcher + CTA.
        HStack {
            if store.trips.count > 1 {
                Button {
                    onNavigate(.trips)
                } label: {
                    let others = store.trips.count - 1
                    Text("\(others) other trip\(others == 1 ? "" : "s") →")
                        .mpFont(.body, weight: .semibold)
                        .foregroundStyle(MPColors.accent)
                        .frame(minHeight: MPSpacing.minTouchTarget)
                }
                .buttonStyle(.plain)
            }
            Spacer()
            MPButton("Plan a Trip", systemImage: "plus", variant: .primary) {
                onNavigate(.newTrip)
            }
        }
        .padding(.top, MPSpacing.xs)
    }

    private func countdownHero(trip: TripSummary) -> some View {
        let countdown = TripDateFormatting.daysUntil(trip.startDate)
        let departed = countdown.map { $0 < 0 } ?? false
        let subtitleLocation = trip.locationLabel.isEmpty
            ? (departed ? "In progress / past" : "Upcoming trip")
            : trip.locationLabel

        return VStack(alignment: .leading, spacing: MPSpacing.xxs) {
            Text("\(trip.name) · \(subtitleLocation)")
                .mpFont(.label)
                .foregroundStyle(MPColors.ink)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)

            if !departed, let countdown {
                if dynamicTypeSize > .large {
                    VStack(alignment: .leading, spacing: MPSpacing.xxs) {
                        countdownNumeral(countdown)
                        countdownCaption(countdown)
                    }
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: MPSpacing.xs) {
                            countdownNumeral(countdown)
                            countdownCaption(countdown)
                        }
                        VStack(alignment: .leading, spacing: MPSpacing.xxs) {
                            countdownNumeral(countdown)
                            countdownCaption(countdown)
                        }
                    }
                }
            } else {
                Text(trip.name)
                    .mpFont(.display)
                    .foregroundStyle(MPColors.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(TripDateFormatting.dateRange(start: trip.startDate, end: trip.endDate))
                .mpFont(.body)
                .foregroundStyle(MPColors.ink)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, MPSpacing.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MPColors.canvasBase)
        .accessibilityIdentifier("trip.home.summary")
    }

    private func countdownNumeral(_ countdown: Int) -> some View {
        Text(countdown == 0 ? "Today" : "\(countdown)")
            .mpFont(.display, monospacedDigits: true)
            .foregroundStyle(MPColors.ink)
    }

    private func countdownCaption(_ countdown: Int) -> some View {
        Text(countdown == 0 ? "Departure day!" : (countdown == 1 ? "day to go" : "days to go"))
            .mpFont(.body, weight: .semibold)
            .foregroundStyle(MPColors.ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func readinessCard(readiness: TripReadinessSnapshot) -> some View {
        let rows: [(String, Int)] = [
            ("Packing", readiness.breakdown.packing),
            ("Shopping", readiness.breakdown.shopping),
            ("Shipping", readiness.breakdown.shipping),
            ("Documents", readiness.breakdown.documents),
            ("Outfits", readiness.breakdown.outfits),
            ("Activities", readiness.breakdown.activityPrep),
        ]

        return MPCard {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: MPSpacing.md) {
                    MPReadinessRing(value: Double(readiness.overall))
                    readinessTitle
                }
                VStack(alignment: .leading, spacing: MPSpacing.sm) {
                    MPReadinessRing(value: Double(readiness.overall))
                    readinessTitle
                }
            }

            readinessBreakdown(rows)
                .padding(.top, MPSpacing.xs)
        }
    }

    @ViewBuilder
    private func readinessBreakdown(_ rows: [(String, Int)]) -> some View {
        if dynamicTypeSize > .large {
            VStack(alignment: .leading, spacing: MPSpacing.sm) {
                ForEach(rows, id: \.0) { label, pct in
                    readinessBreakdownRow(label: label, pct: pct)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: MPSpacing.sm) {
                ForEach(Array(stride(from: 0, to: rows.count, by: 2)), id: \.self) { index in
                    HStack(alignment: .top, spacing: MPSpacing.md) {
                        readinessBreakdownRow(label: rows[index].0, pct: rows[index].1)
                        if index + 1 < rows.count {
                            readinessBreakdownRow(label: rows[index + 1].0, pct: rows[index + 1].1)
                        }
                    }
                }
            }
        }
    }

    private func readinessBreakdownRow(label: String, pct: Int) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(label)
                    .mpFont(.label)
                    .foregroundStyle(MPColors.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Text("\(pct)%")
                    .mpFont(.label, monospacedDigits: true)
                    .foregroundStyle(MPColors.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            MPProgressBar(value: Double(pct), tint: MPColors.inkSoft, label: "\(label) progress")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("\(label) progress"))
        .accessibilityValue(Text("\(pct) percent"))
    }

    private var readinessTitle: some View {
        VStack(alignment: .leading, spacing: MPSpacing.xxs) {
            Text("Trip Readiness")
                .mpFont(.body, weight: .bold)
                .foregroundStyle(MPColors.ink)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
            Text("Across packing, shopping, shipping and more")
                .mpFont(.caption)
                .foregroundStyle(MPColors.ink)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var chatImportBanner: some View {
        Button {
            onNavigate(.importFromChat)
        } label: {
            ViewThatFits(in: .horizontal) {
                chatImportBannerContent(stackedAction: false)
                chatImportBannerContent(stackedAction: true)
            }
        }
        .buttonStyle(MPCardButtonStyle())
        .background(MPColors.surface)
    }

    private func chatImportBannerContent(stackedAction: Bool) -> some View {
        let copy = VStack(alignment: .leading, spacing: 2) {
            Text("New: start a trip from a group chat")
                .mpFont(.body, weight: .bold)
                .foregroundStyle(MPColors.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text("Paste the chat — we’ll find the dates, spot & crew")
                .mpFont(.caption)
                .foregroundStyle(MPColors.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)

        let action = Text("Try it")
            .mpFont(.label, weight: .semibold)
            .foregroundStyle(MPColors.onAccent)
            .multilineTextAlignment(.center)
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(minWidth: MPSpacing.minTouchTarget, minHeight: MPSpacing.minTouchTarget)
            .background(
                RoundedRectangle(cornerRadius: MPRadius.md, style: .continuous)
                    .fill(MPColors.accent)
            )

        return Group {
            if stackedAction {
                VStack(alignment: .leading, spacing: MPSpacing.sm) {
                    HStack(alignment: .top, spacing: MPSpacing.sm) {
                        Image(systemName: "sparkles")
                            .font(.title3)
                            .foregroundStyle(MPColors.inkSoft)
                            .accessibilityHidden(true)
                        copy
                    }
                    action
                }
            } else {
                HStack(spacing: MPSpacing.sm) {
                    Image(systemName: "sparkles")
                        .font(.title3)
                        .foregroundStyle(MPColors.inkSoft)
                        .accessibilityHidden(true)
                    copy
                    action
                }
            }
        }
    }

    private func perTravelerCard(readiness: TripReadinessSnapshot) -> some View {
        MPCard {
            MPSectionHeader("Who’s packed?", actionTitle: "Packing →") {
                onNavigate(.packing)
            }

            if readiness.perTraveler.isEmpty {
                Text("Add travelers and packing items to see progress.")
                    .mpFont(.body)
                    .foregroundStyle(MPColors.inkSoft)
            } else {
                VStack(spacing: MPSpacing.sm) {
                    ForEach(readiness.perTraveler) { entry in
                        HStack(spacing: MPSpacing.sm) {
                            MPMemberDot(name: entry.member.name, colorHex: entry.member.colorHex)

                            VStack(alignment: .leading, spacing: 5) {
                                HStack(alignment: .firstTextBaseline) {
                                    HStack(spacing: 4) {
                                        Text(entry.member.name)
                                            .mpFont(.label)
                                            .foregroundStyle(MPColors.ink)
                                        if !entry.member.joined && entry.member.role != .owner {
                                            Text("(invited)")
                                                .mpFont(.caption)
                                                .foregroundStyle(MPColors.ink)
                                        }
                                    }
                                    Spacer(minLength: 4)
                                    Text("\(entry.packed)/\(entry.total) · \(entry.percent)%")
                                        .mpFont(.caption, weight: .medium, monospacedDigits: true)
                                        .foregroundStyle(MPColors.ink)
                                }

                                MPProgressBar(
                                    value: Double(entry.percent),
                                    tint: MPColors.fromHex(entry.member.colorHex),
                                    label: "\(entry.member.name) packing progress"
                                )
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    private func weatherPreviewCard(trip: TripSummary, weather: [TripWeatherSummary]) -> some View {
        let destination = trip.city.isEmpty ? "your destination" : trip.city
        return MPCard {
            MPSectionHeader("Weather in \(destination)", actionTitle: "Daily plans →") {
                onNavigate(.days)
            }

            if weather.isEmpty {
                Text("No forecast yet — forecasts appear within ~16 days of departure when a destination city is set.")
                    .mpFont(.body)
                    .foregroundStyle(MPColors.inkSoft)
            } else {
                VStack(spacing: MPSpacing.xs) {
                    ForEach(weather.prefix(5)) { day in
                        Button {
                            onNavigate(.dayDetail(date: day.date))
                        } label: {
                            HStack {
                                Text("\(TripDateFormatting.weekdayShort(day.date)) \(TripDateFormatting.shortDate(day.date))")
                                    .mpFont(.body, weight: .medium)
                                    .foregroundStyle(MPColors.accent)
                                Spacer(minLength: MPSpacing.xs)
                                if day.hasForecast, let low = day.tMin, let high = day.tMax {
                                    HStack(spacing: 6) {
                                        Image(systemName: day.systemImage)
                                            .foregroundStyle(MPColors.inkSoft)
                                            .accessibilityHidden(true)
                                        Text("\(Int(low.rounded()))° / \(Int(high.rounded()))°")
                                            .mpFont(.label, monospacedDigits: true)
                                            .foregroundStyle(MPColors.ink)
                                    }
                                } else {
                                    Text("Forecast unavailable")
                                        .mpFont(.caption)
                                        .foregroundStyle(MPColors.inkSoft)
                                }
                            }
                            .frame(minHeight: MPSpacing.minTouchTarget)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func deliveriesSummaryText(undeliveredCount: Int, problemCount: Int) -> some View {
        let base = "\(undeliveredCount) shipment\(undeliveredCount == 1 ? "" : "s") not delivered yet"
        if problemCount > 0 {
            let attn = " — \(problemCount) need\(problemCount == 1 ? "s" : "") attention."
            Text("\(Text(base).foregroundStyle(MPColors.inkSoft))\(Text(attn).bold().foregroundStyle(MPColors.danger))")
                .mpFont(.body)
        } else {
            Text("\(base).")
                .mpFont(.body)
                .foregroundStyle(MPColors.inkSoft)
        }
    }

    // MARK: - Prioritized Recommended Actions

    private struct SuggestedAction: Identifiable {
        let id: String
        let systemImage: String
        let title: String
        let destination: TripRouteDestination
    }

    private func recommendedActions(for snapshot: TripDetailSnapshot) -> [SuggestedAction] {
        var result: [SuggestedAction] = []

        if snapshot.shipments.contains(where: \.status.isProblem) {
            result.append(SuggestedAction(
                id: "delayed-ship",
                systemImage: "exclamationmark.triangle",
                title: "Review a delayed shipment",
                destination: .shipments
            ))
        }

        let needItems = snapshot.items.filter { $0.status.isStillToBuy }
        if !needItems.isEmpty {
            let noun = needItems.count == 1 ? "item" : "items"
            result.append(SuggestedAction(
                id: "order-missing",
                systemImage: "cart",
                title: "Order \(needItems.count) missing \(noun)",
                destination: .bag
            ))
        }

        if snapshot.items.contains(where: { $0.required && !$0.packed }) {
            result.append(SuggestedAction(
                id: "finish-packing",
                systemImage: "checklist",
                title: "Finish your packing list",
                destination: .packing
            ))
        }

        if let theme = snapshot.themes.first(where: { $0.status != .approved }) {
            result.append(SuggestedAction(
                id: "approve-theme",
                systemImage: "paintpalette",
                title: "Confirm the “\(theme.name)” theme",
                destination: .group
            ))
        }

        if let keyDate = snapshot.themes.compactMap(\.date).first,
           let me = snapshot.currentMemberId,
           !snapshot.outfits.contains(where: { $0.memberId == me && $0.date == keyDate && $0.chosen }) {
            result.append(SuggestedAction(
                id: "pick-outfit",
                systemImage: "tshirt",
                title: "Choose your \(TripDateFormatting.weekdayShort(keyDate)) outfit",
                destination: .dayDetail(date: keyDate)
            ))
        }

        if snapshot.members.contains(where: { !$0.joined }) {
            result.append(SuggestedAction(
                id: "invite-crew",
                systemImage: "envelope",
                title: "Invite travelers who haven’t joined yet",
                destination: .group
            ))
        }

        return result
    }
}

// MARK: - Previews

#Preview("Home — Populated (Light)") {
    NavigationStack {
        TripHomeView(store: TripUIPreviewStores.populated())
    }
    .preferredColorScheme(.light)
}

#Preview("Home — Dark Mode") {
    NavigationStack {
        TripHomeView(store: TripUIPreviewStores.populated())
    }
    .preferredColorScheme(.dark)
}

#Preview("Home — Offline + Pending Sync") {
    NavigationStack {
        TripHomeView(store: TripUIPreviewStores.populated(syncState: .offline(pendingCount: 3)))
    }
}

#Preview("Home — No Trips") {
    NavigationStack {
        TripHomeView(store: TripUIPreviewStores.noTrips())
    }
}

#Preview("Home — Loading Skeleton") {
    NavigationStack {
        TripHomeView(store: TripUIPreviewStores.loading())
    }
}

#Preview("Home — Failure") {
    NavigationStack {
        TripHomeView(store: TripUIPreviewStores.failed())
    }
}

#Preview("Home — Accessibility XXXL") {
    NavigationStack {
        TripHomeView(store: TripUIPreviewStores.populated())
    }
    .environment(\.dynamicTypeSize, .accessibility3)
}
