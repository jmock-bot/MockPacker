import SwiftUI
import MockPackerUIStyle

/// Native SwiftUI sheet for adding or editing a packing item, mirroring `src/components/ItemFormModal.tsx`.
///
/// Enforces PR #23 / migration 007 URL validation (`http`/`https` only) before submitting.
public struct PackingItemEditorSheet: View {
    private let existingItem: PackingItemModel?
    private let members: [TripMemberSummary]
    private let activities: [TripActivitySummary]
    private let tripDays: [String]
    private let onSave: @MainActor (PackingItemDraft) async -> String?

    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var category: String
    @State private var qty: Int
    @State private var memberId: String
    @State private var status: BagStatus
    @State private var required: Bool
    @State private var lastMinute: Bool
    @State private var day: String
    @State private var activityId: String
    @State private var storeName: String
    @State private var priceText: String
    @State private var productUrl: String
    @State private var notes: String

    @State private var linkInvalid = false
    @State private var submitError: String?
    @State private var isSaving = false

    public init(
        existingItem: PackingItemModel?,
        members: [TripMemberSummary],
        activities: [TripActivitySummary],
        tripDays: [String],
        onSave: @MainActor @escaping (PackingItemDraft) async -> String?
    ) {
        self.existingItem = existingItem
        self.members = members
        self.activities = activities
        self.tripDays = tripDays
        self.onSave = onSave

        _name = State(initialValue: existingItem?.name ?? "")
        _category = State(initialValue: existingItem?.category ?? "Clothing")
        _qty = State(initialValue: existingItem?.qty ?? 1)
        _memberId = State(initialValue: existingItem?.memberId ?? "")
        _status = State(initialValue: existingItem?.status ?? .own)
        _required = State(initialValue: existingItem?.required ?? true)
        _lastMinute = State(initialValue: existingItem?.lastMinute ?? false)
        _day = State(initialValue: existingItem?.day ?? "")
        _activityId = State(initialValue: existingItem?.activityId ?? "")
        _storeName = State(initialValue: existingItem?.store ?? "")
        _priceText = State(initialValue: existingItem?.estPrice.map { String(format: "%.2f", $0) } ?? "")
        _productUrl = State(initialValue: existingItem?.productUrl ?? "")
        _notes = State(initialValue: existingItem?.notes ?? "")
    }

    private var canSubmit: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isSaving
    }

    public var body: some View {
        NavigationStack {
            Form {
                if let submitError {
                    Section {
                        MPWarningBanner(submitError, tone: .danger)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                }

                Section("Basics") {
                    TextField("Item name (e.g. Rain jacket)", text: $name)
                        .mpFont(.body)

                    Picker("Category", selection: $category) {
                        ForEach(PackingCategoryCatalog.ordered, id: \.self) { cat in
                            Text(cat).tag(cat)
                        }
                    }

                    Picker("Assigned traveler", selection: $memberId) {
                        Text("Shared / whole group").tag("")
                        ForEach(members) { member in
                            Text(member.name).tag(member.id)
                        }
                    }

                    Picker("Bag status", selection: $status) {
                        ForEach(BagStatus.allCases, id: \.self) { statusCase in
                            Text(statusCase.label).tag(statusCase)
                        }
                    }

                    Stepper(value: $qty, in: 1...99) {
                        HStack {
                            Text("Quantity")
                            Spacer()
                            Text("\(qty)")
                                .mpFont(.body, weight: .semibold, monospacedDigits: true)
                                .foregroundStyle(MPColors.inkSoft)
                        }
                    }
                }

                Section("Packing flags") {
                    Toggle("Required", isOn: $required)
                        .tint(MPColors.accent)
                    Toggle("Pack at the last minute", isOn: $lastMinute)
                        .tint(MPColors.accent)
                }

                if !tripDays.isEmpty || !activities.isEmpty {
                    Section("Trip schedule") {
                        if !tripDays.isEmpty {
                            Picker("Recommended day", selection: $day) {
                                Text("Any day").tag("")
                                ForEach(tripDays, id: \.self) { iso in
                                    Text("\(TripDateFormatting.weekdayShort(iso)) \(TripDateFormatting.shortDate(iso))")
                                        .tag(iso)
                                }
                            }
                        }

                        if !activities.isEmpty {
                            Picker("For activity", selection: $activityId) {
                                Text("None").tag("")
                                ForEach(activities) { activity in
                                    Text(activity.name).tag(activity.id)
                                }
                            }
                        }
                    }
                }

                Section {
                    TextField("Store / retailer", text: $storeName)

                    TextField("Est. price (e.g. 49.99)", text: $priceText)
                        #if os(iOS)
                        .keyboardType(.decimalPad)
                        #endif

                    TextField("Product link (https://…)", text: $productUrl)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                        #endif
                        .onChange(of: productUrl) { _, _ in
                            linkInvalid = false
                        }

                    if linkInvalid {
                        Text(TripDateFormatting.invalidLinkMessage)
                            .mpFont(.caption)
                            .foregroundStyle(MPColors.danger)
                    }
                } header: {
                    Text("Shopping details (optional)")
                } footer: {
                    Text("Product links must start with https:// or http://.")
                }

                Section("Notes") {
                    TextField("Packing reminders, sizes, or care notes", text: $notes, axis: .vertical)
                        .lineLimit(2...5)
                }
            }
            .navigationTitle(existingItem == nil ? "Add item" : "Edit item")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .disabled(isSaving)
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button(existingItem == nil ? "Add" : "Save") {
                        Task { await save() }
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(canSubmit ? MPColors.accent : MPColors.inkFaint)
                    .disabled(!canSubmit)
                }
            }
        }
        .tint(MPColors.accent)
    }

    private func save() async {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, !isSaving else { return }

        let trimmedUrl = productUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        var validatedUrl: String?
        if !trimmedUrl.isEmpty {
            guard let safe = TripDateFormatting.validatedWebURL(trimmedUrl) else {
                linkInvalid = true
                return
            }
            validatedUrl = safe
        }

        let cleanedPrice = priceText
            .replacingOccurrences(of: "$", with: "")
            .replacingOccurrences(of: ",", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let parsedPrice = Double(cleanedPrice).flatMap { $0 >= 0 ? $0 : nil }

        let draft = PackingItemDraft(
            name: trimmedName,
            category: category,
            qty: max(1, min(qty, 99)),
            memberId: memberId.isEmpty ? nil : memberId,
            status: status,
            required: required,
            lastMinute: lastMinute,
            day: day.isEmpty ? nil : day,
            activityId: activityId.isEmpty ? nil : activityId,
            store: storeName.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty,
            estPrice: parsedPrice,
            productUrl: validatedUrl,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        )

        isSaving = true
        submitError = nil
        let errorMessage = await onSave(draft)
        isSaving = false

        if let errorMessage {
            submitError = errorMessage
        } else {
            dismiss()
        }
    }
}

private extension String {
    var nilIfEmpty: String? {
        isEmpty ? nil : self
    }
}

// MARK: - Previews

#Preview("Add Item Sheet") {
    PackingItemEditorSheet(
        existingItem: nil,
        members: TripUIFixtures.sampleMembers,
        activities: TripUIFixtures.sampleSnapshot.activities,
        tripDays: TripUIFixtures.sampleSnapshot.tripDays
    ) { _ in nil }
}

#Preview("Edit Item Sheet") {
    PackingItemEditorSheet(
        existingItem: TripUIFixtures.sampleSnapshot.items[2],
        members: TripUIFixtures.sampleMembers,
        activities: TripUIFixtures.sampleSnapshot.activities,
        tripDays: TripUIFixtures.sampleSnapshot.tripDays
    ) { _ in nil }
}
