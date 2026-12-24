import MockPackerCore
import SwiftUI

struct PackingView: View {
    enum StatusFilter: String, CaseIterable {
        case all = "All", toPack = "To pack", packed = "Packed", toBuy = "To buy"

        func includes(_ item: PackingItem) -> Bool {
            switch self {
            case .all: true
            case .toPack: !item.packed
            case .packed: item.packed
            case .toBuy: item.status.stillToBuy
            }
        }
    }

    enum OwnerFilter: Hashable {
        case everyone, shared, member(TripMember.ID)

        func includes(_ item: PackingItem) -> Bool {
            switch self {
            case .everyone: true
            case .shared: item.memberId == nil
            case .member(let id): item.memberId == id
            }
        }
    }

    @Environment(TripStore.self) private var store
    @State private var status = StatusFilter.all
    @State private var owner = OwnerFilter.everyone

    var body: some View {
        let items = store.data.items
        let packed = items.filter(\.packed).count
        let categories = PackingCategory.group(items.filter { status.includes($0) && owner.includes($0) })

        NavigationStack {
            List {
                Section {
                    ProgressView(value: Double(packed), total: Double(max(items.count, 1))) {
                        Text("\(packed) of \(items.count) packed")
                    }
                    Picker("Show", selection: $status) {
                        ForEach(StatusFilter.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    .pickerStyle(.segmented)
                    Picker("Traveler", selection: $owner) {
                        Text("Everyone").tag(OwnerFilter.everyone)
                        ForEach(store.data.members.filter { $0.role != .viewer }) {
                            Text($0.name).tag(OwnerFilter.member($0.id))
                        }
                        Text("Shared").tag(OwnerFilter.shared)
                    }
                }

                ForEach(categories) { category in
                    Section(category.name) {
                        ForEach(category.items) { item in
                            ItemRow(item: item, owner: ownerName(of: item)) {
                                withAnimation { store.setPacked(!item.packed, for: item.id) }
                            }
                        }
                    }
                }
            }
            .overlay {
                if categories.isEmpty {
                    ContentUnavailableView("Nothing matches", systemImage: "checklist", description: Text("Try a different traveler or status."))
                        .allowsHitTesting(false)
                }
            }
            .canvasBackground()
            .navigationTitle("Packing")
            .sensoryFeedback(.success, trigger: packed) { old, new in new > old }
        }
    }

    private func ownerName(of item: PackingItem) -> String {
        store.data.members.first { $0.id == item.memberId }?.name ?? "Shared"
    }
}

private struct ItemRow: View {
    let item: PackingItem
    let owner: String
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(systemName: item.packed ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(Color.accentColor)
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.qty > 1 ? "\(item.name) ×\(item.qty)" : item.name)
                        .strikethrough(item.packed)
                        .foregroundStyle(item.packed ? Color.muted : .primary)
                    Text(details)
                        .font(.footnote)
                        .foregroundStyle(Color.muted)
                    if let notes = item.notes {
                        Text(notes)
                            .font(.footnote)
                            .foregroundStyle(Color.muted)
                    }
                }
                Spacer(minLength: 0)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.name)
        .accessibilityValue([item.packed ? "Packed" : "Not packed", item.qty > 1 ? "Quantity \(item.qty)" : nil, details, item.notes]
            .compactMap(\.self).joined(separator: ", "))
        .accessibilityAddTraits(.isToggle)
        .accessibilityAction(.default, toggle)
    }

    private var details: String {
        [
            owner,
            item.status == .own ? nil : item.status.label,
            item.required ? nil : "Optional",
            item.lastMinute ? "Last minute" : nil,
            item.day?.shortText,
        ].compactMap(\.self).joined(separator: " · ")
    }
}
