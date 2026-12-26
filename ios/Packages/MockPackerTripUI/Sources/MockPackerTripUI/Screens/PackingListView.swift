import SwiftUI
import MockPackerUIStyle

/// Packing list status filter matching `src/pages/PackingPage.tsx`.
public enum PackingStatusFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case unpacked
    case packed
    case toBuy

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .all: return "All"
        case .unpacked: return "To pack"
        case .packed: return "Packed"
        case .toBuy: return "To buy"
        }
    }
}

/// Traveler scope filter for the packing checklist.
public enum PackingMemberFilter: Equatable, Hashable, Sendable {
    case all
    case shared
    case member(String)
}

/// P0 Screen: Native Packing checklist with 20-category grouping, traveler & status filters,
/// per-person progress, optimistic packing toggles, quantity/status controls, add/edit sheet,
/// and visible offline/pending/failed sync states.
public struct PackingListView: View {
    @Bindable private var store: TripUIStore
    private let onNavigate: (TripRouteDestination) -> Void

    @State private var memberFilter: PackingMemberFilter = .all
    @State private var statusFilter: PackingStatusFilter = .all
    @State private var searchText = ""
    @State private var isAddingItem = false
    @State private var editingItem: PackingItemModel?
    @State private var itemPendingDeletion: PackingItemModel?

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

                switch store.detailPhase {
                case .loading:
                    MPSkeletonListView(label: "Loading the packing list", cardCount: 4)

                case .failed(let message):
                    MPWarningBanner(message, tone: .danger, actionTitle: "Retry") {
                        Task { await store.loadTrips() }
                    }

                case .loaded(nil):
                    noTripSelectedEmptyState

                case .loaded(let snapshot?):
                    checklistContent(snapshot: snapshot)
                }
            }
            .padding(.horizontal, MPSpacing.gutter)
            .padding(.vertical, MPSpacing.md)
            .mpTabBarScrollClearance()
        }
        .mpClearFloatingTabBar()
        .mpCanvasBackground()
        .navigationTitle("Packing")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .refreshable {
            await store.loadTrips()
        }
        .sheet(isPresented: $isAddingItem) {
            if let snapshot = store.activeSnapshot {
                PackingItemEditorSheet(
                    existingItem: nil,
                    members: snapshot.members,
                    activities: snapshot.activities,
                    tripDays: snapshot.tripDays
                ) { draft in
                    await store.addItem(draft)
                }
            }
        }
        .sheet(item: $editingItem) { item in
            if let snapshot = store.activeSnapshot {
                PackingItemEditorSheet(
                    existingItem: item,
                    members: snapshot.members,
                    activities: snapshot.activities,
                    tripDays: snapshot.tripDays
                ) { draft in
                    await store.updateItem(itemId: item.id, draft: draft)
                }
            }
        }
        .confirmationDialog(
            "Remove “\(itemPendingDeletion?.name ?? "")”?",
            isPresented: Binding(
                get: { itemPendingDeletion != nil },
                set: { if !$0 { itemPendingDeletion = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Remove item", role: .destructive) {
                if let target = itemPendingDeletion {
                    itemPendingDeletion = nil
                    Task { await store.deleteItem(itemId: target.id) }
                }
            }
            Button("Cancel", role: .cancel) {
                itemPendingDeletion = nil
            }
        } message: {
            Text("This removes the item from the trip’s packing list for everyone.")
        }
    }

    // MARK: - Empty No-Trip State

    private var noTripSelectedEmptyState: some View {
        MPEmptyStateView(
            systemImage: "checklist",
            title: "No trip selected",
            message: "Create or open a trip first — the packing list lives inside a trip."
        ) {
            MPButton("Go to Trips", systemImage: "suitcase", variant: .primary) {
                onNavigate(.trips)
            }
        }
    }

    // MARK: - Main Checklist Content

    @ViewBuilder
    private func checklistContent(snapshot: TripDetailSnapshot) -> some View {
        let canContribute = snapshot.currentUserRole.canContribute
        let allItems = snapshot.items
        let packedCount = allItems.filter(\.packed).count
        let overallPct = allItems.isEmpty ? 0 : (Double(packedCount) / Double(allItems.count)) * 100
        let lastMinuteItems = allItems.filter { $0.lastMinute && !$0.packed }
        let filtered = filteredItems(from: allItems)
        let grouped = groupedByCategory(filtered)

        packingSearchField

        // Hero + Add Item button.
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .bottom, spacing: MPSpacing.sm) {
                packingHeroBlock(packedCount: packedCount, total: allItems.count, pct: overallPct)
                Spacer(minLength: MPSpacing.xs)
                if canContribute {
                    addItemButton
                }
            }
            VStack(alignment: .leading, spacing: MPSpacing.sm) {
                packingHeroBlock(packedCount: packedCount, total: allItems.count, pct: overallPct)
                if canContribute {
                    addItemButton
                }
            }
        }
        .padding(.top, MPSpacing.xs)

        MPProgressBar(value: overallPct, tint: MPColors.inkSoft, label: "Overall packing progress")

        if !canContribute {
            MPWarningBanner(
                "You’re viewing this trip as a Viewer — packing checkboxes and edits are read-only.",
                tone: .info,
                systemImage: "eye"
            )
        }

        // Per-traveler progress filter strip.
        travelerFilterStrip(snapshot: snapshot)

        // Status filter pills.
        statusFilterBar(allItems: allItems)

        // Last-minute callout card.
        if !lastMinuteItems.isEmpty && statusFilter == .all && searchText.trimmingCharacters(in: .whitespaces).isEmpty {
            lastMinuteCallout(items: lastMinuteItems)
        }

        // Grouped checklist or empty filter state.
        if grouped.isEmpty {
            let hasAnyFilters = memberFilter != .all || statusFilter != .all || !searchText.isEmpty
            MPEmptyStateView(
                systemImage: "bag",
                title: allItems.isEmpty ? "No packing items yet" : "Nothing matches these filters",
                message: allItems.isEmpty
                    ? "Add your first item to start building this trip’s checklist."
                    : "Try a different traveler, status filter, or search term."
            ) {
                if hasAnyFilters {
                    MPButton("Clear filters", variant: .secondary) {
                        memberFilter = .all
                        statusFilter = .all
                        searchText = ""
                    }
                } else if canContribute {
                    MPButton("Add item", systemImage: "plus", variant: .primary) {
                        isAddingItem = true
                    }
                }
            }
        } else {
            VStack(spacing: MPSpacing.sm) {
                ForEach(grouped, id: \.category) { group in
                    categoryCard(
                        category: group.category,
                        items: group.items,
                        members: snapshot.members,
                        canContribute: canContribute
                    )
                }
            }
        }
    }

    private func packingHeroBlock(packedCount: Int, total: Int, pct: Double) -> some View {
        VStack(alignment: .leading, spacing: MPSpacing.xxs) {
            Text("Packing")
                .mpFont(.label)
                .foregroundStyle(MPColors.ink)
                .fixedSize(horizontal: false, vertical: true)

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: MPSpacing.xs) {
                    packingCountNumeral(packedCount)
                    packingCountCaption(total: total, pct: pct)
                }
                VStack(alignment: .leading, spacing: MPSpacing.xxs) {
                    packingCountNumeral(packedCount)
                    packingCountCaption(total: total, pct: pct)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func packingCountNumeral(_ packedCount: Int) -> some View {
        Text("\(packedCount)")
            .mpFont(.display, monospacedDigits: true)
            .foregroundStyle(MPColors.ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func packingCountCaption(total: Int, pct: Double) -> some View {
        Text("of \(total) packed · \(Int(pct.rounded()))%")
            .mpFont(.body, weight: .semibold, monospacedDigits: true)
            .foregroundStyle(MPColors.ink)
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var addItemButton: some View {
        MPButton("Add item", systemImage: "plus", variant: .primary, size: .md) {
            isAddingItem = true
        }
    }

    private func travelerFilterStrip(snapshot: TripDetailSnapshot) -> some View {
        let sharedCount = snapshot.items.filter { $0.memberId == nil }.count
        let progressByMember = Dictionary(
            uniqueKeysWithValues: snapshot.readiness.perTraveler.map { ($0.member.id, $0) }
        )

        return MPWrapLayout(spacing: MPSpacing.xs) {
            MPFilterChip(
                "All travelers",
                count: snapshot.items.count,
                isSelected: memberFilter == .all
            ) {
                memberFilter = .all
            }

            MPFilterChip(
                "Shared",
                count: sharedCount,
                isSelected: memberFilter == .shared
            ) {
                memberFilter = .shared
            }

            ForEach(snapshot.members.filter { $0.role != .viewer }) { member in
                let progress = progressByMember[member.id]
                let label = progress.map { "\(member.name) \($0.percent)%" } ?? member.name
                MPFilterChip(
                    label,
                    count: progress?.total,
                    isSelected: memberFilter == .member(member.id)
                ) {
                    memberFilter = .member(member.id)
                }
            }
        }
        .accessibilityLabel("Filter by traveler")
    }

    private func statusFilterBar(allItems: [PackingItemModel]) -> some View {
        let counts: [PackingStatusFilter: Int] = [
            .all: allItems.count,
            .unpacked: allItems.filter { !$0.packed }.count,
            .packed: allItems.filter(\.packed).count,
            .toBuy: allItems.filter { $0.status.isStillToBuy }.count,
        ]

        return MPWrapLayout(spacing: MPSpacing.xs) {
            ForEach(PackingStatusFilter.allCases) { status in
                MPFilterChip(
                    status.title,
                    count: counts[status],
                    isSelected: statusFilter == status
                ) {
                    statusFilter = status
                }
            }
        }
        .accessibilityLabel("Filter by status")
    }

    private func lastMinuteCallout(items: [PackingItemModel]) -> some View {
        let previewNames = items.prefix(6).map(\.name).joined(separator: " · ")
        let suffix = items.count > 6 ? "…" : ""
        let shape = RoundedRectangle(cornerRadius: MPRadius.lg, style: .continuous)

        return VStack(alignment: .leading, spacing: MPSpacing.xxs) {
            HStack(spacing: 6) {
                Image(systemName: "clock")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(MPColors.warning)
                    .accessibilityHidden(true)
                Text("Last-minute items (\(items.count))")
                    .mpFont(.body, weight: .semibold)
                    .foregroundStyle(MPColors.ink)
            }
            Text("\(previewNames)\(suffix) — don’t pack these until departure day.")
                .mpFont(.caption)
                .foregroundStyle(MPColors.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(MPSpacing.md)
        .background(shape.fill(MPColors.surfaceAlt))
        .overlay(shape.strokeBorder(MPColors.border, lineWidth: 1))
    }

    private var packingSearchField: some View {
        let shape = RoundedRectangle(cornerRadius: MPRadius.md, style: .continuous)
        return HStack(alignment: .center, spacing: MPSpacing.xs) {
            Image(systemName: "magnifyingglass")
                .font(.body)
                .foregroundStyle(MPColors.inkSoft)
                .accessibilityHidden(true)
            TextField(
                "Search packing items",
                text: $searchText,
                prompt: Text("Search packing items").foregroundStyle(MPColors.ink),
                axis: .vertical
            )
                .mpFont(.body)
                .foregroundStyle(MPColors.ink)
                .lineLimit(1...3)
                .fixedSize(horizontal: false, vertical: true)
                #if os(iOS)
                .textInputAutocapitalization(.never)
                #endif
                .autocorrectionDisabled()
                .accessibilityLabel("Search packing items")
        }
        .padding(.horizontal, MPSpacing.sm)
        .padding(.vertical, MPSpacing.sm)
        .frame(minHeight: MPSpacing.minTouchTarget)
        .background(shape.fill(MPColors.surface))
        .overlay(shape.strokeBorder(MPColors.borderControl, lineWidth: 1))
    }

    private func categoryCard(
        category: String,
        items: [PackingItemModel],
        members: [TripMemberSummary],
        canContribute: Bool
    ) -> some View {
        let packedInCategory = items.filter(\.packed).count

        return MPCard(padding: 0) {
            HStack {
                Text(category)
                    .mpFont(.body, weight: .bold)
                    .foregroundStyle(MPColors.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("\(packedInCategory)/\(items.count)")
                    .mpFont(.label, monospacedDigits: true)
                    .foregroundStyle(MPColors.ink)
            }
            .padding(.horizontal, MPSpacing.md)
            .padding(.vertical, MPSpacing.sm)
            .background(MPColors.surface)

            Divider().overlay(MPColors.border)

            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    let member = members.first(where: { $0.id == item.memberId })
                    packingItemRow(
                        item: item,
                        member: member,
                        syncState: store.itemSyncStates[item.id] ?? .synced,
                        canContribute: canContribute
                    )
                    if index < items.count - 1 {
                        Divider()
                            .overlay(MPColors.border)
                            .padding(.leading, MPSpacing.md)
                    }
                }
            }
        }
    }

    private func packingItemRow(
        item: PackingItemModel,
        member: TripMemberSummary?,
        syncState: PackingItemSyncState,
        canContribute: Bool
    ) -> some View {
        HStack(alignment: .top, spacing: MPSpacing.xs) {
            // 44pt accessible checkbox.
            Button {
                Task { await store.togglePacked(itemId: item.id) }
            } label: {
                Image(systemName: item.packed ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(item.packed ? MPColors.accent : MPColors.borderControl)
                    .frame(width: MPSpacing.minTouchTarget, height: MPSpacing.minTouchTarget)
            }
            .buttonStyle(.plain)
            .disabled(!canContribute)
            .accessibilityLabel("Mark \(item.name) as packed")
            .accessibilityValue(item.packed ? "Packed" : "Not packed")

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(item.name)
                        .mpFont(.body, weight: .medium)
                        .strikethrough(item.packed, color: MPColors.inkSoft)
                        .foregroundStyle(MPColors.ink)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)

                    if item.qty > 1 {
                        Text("×\(item.qty)")
                            .mpFont(.caption, weight: .bold, monospacedDigits: true)
                            .foregroundStyle(MPColors.inkSoft)
                    }
                }

                // Metadata badges wrapped cleanly for Dynamic Type.
                MPWrapLayout(spacing: 6) {
                    if let member {
                        MPMemberChip(name: member.name, colorHex: member.colorHex)
                    } else {
                        MPChip("Shared", tone: .neutral)
                    }

                    MPChip(item.status.label, tone: item.status.chipTone)

                    if !item.required {
                        MPChip("Optional", tone: .neutral)
                    }
                    if item.lastMinute {
                        MPChip("Last minute", tone: .warning)
                    }
                    if let day = item.day {
                        MPChip(TripDateFormatting.shortDate(day), tone: .info)
                    }

                    // Visible per-item sync cue.
                    switch syncState {
                    case .synced:
                        EmptyView()
                    case .pending:
                        MPChip("Pending sync", tone: .warning, systemImage: "arrow.triangle.2.circlepath")
                    case .failed:
                        MPChip("Sync failed", tone: .danger, systemImage: "exclamationmark.triangle")
                    }
                }

                if let notes = item.notes, !notes.isEmpty {
                    Text(notes)
                        .mpFont(.caption)
                        .foregroundStyle(MPColors.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if case .failed(let errorText) = syncState {
                    HStack(spacing: MPSpacing.xs) {
                        Text(errorText)
                            .mpFont(.caption)
                            .foregroundStyle(MPColors.danger)
                        Button("Retry") {
                            Task { await store.retrySync() }
                        }
                        .mpFont(.caption, weight: .bold)
                        .foregroundStyle(MPColors.accent)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 10)
            .background(MPColors.surface)

            // Accessible native Menu for Edit, Quantity, Status, Duplicate, Delete.
            if canContribute {
                Menu {
                    Button {
                        editingItem = item
                    } label: {
                        Label("Edit item", systemImage: "pencil")
                    }

                    Menu {
                        ForEach(BagStatus.allCases, id: \.self) { status in
                            Button {
                                Task { await store.updateBagStatus(itemId: item.id, status: status) }
                            } label: {
                                if item.status == status {
                                    Label(status.label, systemImage: "checkmark")
                                } else {
                                    Text(status.label)
                                }
                            }
                        }
                    } label: {
                        Label("Status: \(item.status.label)", systemImage: "bag")
                    }

                    Menu {
                        Button {
                            Task { await store.updateQuantity(itemId: item.id, qty: item.qty + 1) }
                        } label: {
                            Label("Increase quantity (\(item.qty + 1))", systemImage: "plus")
                        }
                        if item.qty > 1 {
                            Button {
                                Task { await store.updateQuantity(itemId: item.id, qty: item.qty - 1) }
                            } label: {
                                Label("Decrease quantity (\(item.qty - 1))", systemImage: "minus")
                            }
                        }
                    } label: {
                        Label("Quantity: \(item.qty)", systemImage: "number")
                    }

                    Button {
                        Task { await store.duplicateItem(itemId: item.id) }
                    } label: {
                        Label("Duplicate", systemImage: "plus.square.on.square")
                    }

                    Divider()

                    Button(role: .destructive) {
                        itemPendingDeletion = item
                    } label: {
                        Label("Remove item", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(MPColors.inkSoft)
                        .frame(width: MPSpacing.minTouchTarget, height: MPSpacing.minTouchTarget)
                }
                .accessibilityLabel("Actions for \(item.name)")
            }
        }
        .padding(.horizontal, MPSpacing.xs)
        .contentShape(Rectangle())
    }

    // MARK: - Filtering & Category Ordering

    private func filteredItems(from items: [PackingItemModel]) -> [PackingItemModel] {
        let needle = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return items.filter { item in
            switch memberFilter {
            case .all:
                break
            case .shared:
                if item.memberId != nil { return false }
            case .member(let id):
                if item.memberId != id { return false }
            }

            switch statusFilter {
            case .all:
                break
            case .unpacked:
                if item.packed { return false }
            case .packed:
                if !item.packed { return false }
            case .toBuy:
                if !item.status.isStillToBuy { return false }
            }

            if !needle.isEmpty {
                let haystack = [item.name, item.category, item.notes ?? "", item.store ?? ""]
                    .joined(separator: " ")
                    .lowercased()
                if !haystack.contains(needle) { return false }
            }

            return true
        }
    }

    private func groupedByCategory(_ items: [PackingItemModel]) -> [(category: String, items: [PackingItemModel])] {
        var map: [String: [PackingItemModel]] = [:]
        for item in items {
            map[item.category, default: []].append(item)
        }
        return map
            .map { (category: $0.key, items: $0.value) }
            .sorted { lhs, rhs in
                let lRank = PackingCategoryCatalog.sortRank(for: lhs.category)
                let rRank = PackingCategoryCatalog.sortRank(for: rhs.category)
                if lRank != rRank { return lRank < rRank }
                return lhs.category.localizedCaseInsensitiveCompare(rhs.category) == .orderedAscending
            }
    }
}

/// Pure SwiftUI wrapping horizontal layout so chip rows reflow cleanly under large Dynamic Type sizes.
private struct MPWrapLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var rowHeight: CGFloat = 0

        for view in subviews {
            let size = view.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
            if currentX > 0 && currentX + size.width > maxWidth {
                currentX = 0
                currentY += rowHeight + spacing
                rowHeight = 0
            }
            rowHeight = max(rowHeight, size.height)
            currentX += size.width + spacing
        }

        return CGSize(
            width: min(maxWidth, max(currentX - spacing, 0)),
            height: currentY + rowHeight
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var rowHeight: CGFloat = 0

        for view in subviews {
            let size = view.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            if currentX > bounds.minX && currentX + size.width > bounds.maxX {
                currentX = bounds.minX
                currentY += rowHeight + spacing
                rowHeight = 0
            }
            view.place(at: CGPoint(x: currentX, y: currentY), proposal: ProposedViewSize(size))
            rowHeight = max(rowHeight, size.height)
            currentX += size.width + spacing
        }
    }
}

// MARK: - Previews

#Preview("Packing — Populated (Light)") {
    NavigationStack {
        PackingListView(store: TripUIPreviewStores.populated())
    }
    .preferredColorScheme(.light)
}

#Preview("Packing — Dark Mode") {
    NavigationStack {
        PackingListView(store: TripUIPreviewStores.populated())
    }
    .preferredColorScheme(.dark)
}

#Preview("Packing — Offline & Pending / Failed Rows") {
    NavigationStack {
        PackingListView(
            store: TripUIPreviewStores.populated(
                syncState: .failed(message: "1 packing edit couldn’t sync", pendingCount: 2),
                itemSyncStates: [
                    "i-board": .pending,
                    "i-linen": .failed("Server unavailable — tap Retry"),
                ]
            )
        )
    }
}

#Preview("Packing — Viewer Read-Only") {
    NavigationStack {
        PackingListView(store: TripUIPreviewStores.viewerOnly())
    }
}

#Preview("Packing — Empty Checklist") {
    NavigationStack {
        PackingListView(store: TripUIPreviewStores.emptyItems())
    }
}

#Preview("Packing — Loading") {
    NavigationStack {
        PackingListView(store: TripUIPreviewStores.loading())
    }
}

#Preview("Packing — Accessibility XXXL") {
    NavigationStack {
        PackingListView(store: TripUIPreviewStores.populated())
    }
    .environment(\.dynamicTypeSize, .accessibility3)
}
