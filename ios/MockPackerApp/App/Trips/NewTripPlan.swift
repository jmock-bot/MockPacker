import Foundation
import MockPackerCollaborationUI
import MockPackerContracts
import MockPackerCore

/// Turns the new trip form into what the server stores, the way `createTrip` in the
/// web app's TripContext does.
struct NewTripPlan {
    private static let colors = ["#0e7490", "#a16207", "#15803d", "#7c3aed", "#be185d", "#334155"]

    let form: MockPackerCollaborationUI.TripDraft
    let request: CreateTripRequest

    init(_ form: MockPackerCollaborationUI.TripDraft) throws {
        guard let start = form.startDate, let end = form.endDate else { throw RepositoryError.invalidInput }
        self.form = form
        let members = form.travelers.enumerated().map { index, traveler in
            MemberDraft(name: traveler.name.trimmed, email: traveler.email.nilIfBlank, role: .init(traveler.role),
                        color: Self.colors[index % Self.colors.count])
        }
        let activities = form.activities.map { chosen in
            let kind = Catalog.activityKind(chosen.kind)
            return MockPackerContracts.ActivityDraft(
                name: chosen.label, kind: chosen.kind, dressCode: kind.defaultDress,
                setting: kind.defaultSetting ?? "mixed", intensity: kind.defaultIntensity ?? "low"
            )
        }
        request = CreateTripRequest(
            requestID: UUID(),
            trip: MockPackerContracts.TripDraft(
                name: form.name.trimmed, tripType: .init(rawValue: form.kind.rawValue) ?? .group, city: form.city.trimmed,
                region: form.region.trimmed, country: form.country.trimmed, startDate: try LocalDate(todayIso(start)),
                endDate: try LocalDate(todayIso(end)), travelersCount: members.count + 1,
                laundryAvailable: form.laundryAvailable, lodgingType: form.lodgingType, lodgingName: form.lodgingName.nilIfBlank,
                address: form.address.nilIfBlank, departLocation: form.departLocation.nilIfBlank, transport: form.transport,
                lat: form.latitude, lon: form.longitude, notes: form.notes.nilIfBlank
            ),
            members: members, activities: activities, packingItems: []
        )
    }

    /// Made after the trip exists, because each item needs its traveler's ID.
    func packingList(members: [MockPackerContracts.TripMember], activities: [Activity]) -> [MockPackerContracts.PackingItemDraft] {
        let trip = request.trip
        let country = trip.country.lowercased()
        let facts = TripFacts(
            trip_type: trip.tripType.rawValue, transport: trip.transport, lodging_type: trip.lodgingType,
            country: trip.country, laundry_available: trip.laundryAvailable,
            days: eachDay(trip.startDate.rawValue, trip.endDate.rawValue).count,
            international: !country.isEmpty && !["us", "usa", "united states"].contains { country.hasPrefix($0) }
        )
        let generated = generatePackingList(facts, activities: activities.map {
            ActivityFacts(kind: $0.kind, dress_code: $0.dressCode, intensity: $0.intensity, setting: $0.setting)
        })
        let travelers = members.filter { $0.role != .viewer }.map { Optional($0.id) }
        return generated.flatMap { item in
            let activity = item.activityKind.flatMap { kind in activities.first { $0.kind == kind } }
            return (item.perTraveler ? travelers : [nil]).map { member in
                MockPackerContracts.PackingItemDraft(
                    name: item.name, category: item.category, qty: item.qty, required: item.required,
                    status: BagStatus(rawValue: item.status) ?? .need, memberID: member, day: activity?.date,
                    activityID: activity?.id, lastMinute: item.last_minute, notes: item.notes
                )
            }
        }
    }
}

/// Reads a pasted chat with the shared rules, so web and iOS make the same guesses.
struct CoreChatParser: ChatImportParsing {
    func parse(_ raw: String, today: Date) -> MockPackerCollaborationUI.ParsedChatImport {
        let parsed = parseChatImport(raw, today: todayIso(today))
        return .init(
            suggestedName: parsed.suggestedName, city: parsed.city, startDate: parsed.startDate.flatMap(Self.date),
            endDate: parsed.endDate.flatMap(Self.date), travelers: parsed.travelers,
            detectedActivities: parsed.detectedActivities.map { .init(label: $0.label, kind: $0.kind) }
        )
    }

    func splitLines(_ raw: String) -> [ImportedChatLine] {
        splitChatLines(raw).map { ImportedChatLine(authorName: $0.sender ?? "", body: $0.body) }
    }

    /// The start of that day on this phone, which is what the date pickers use.
    private static func date(_ day: String) -> Date? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return Calendar(identifier: .gregorian).date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var nilIfBlank: String? { trimmed.isEmpty ? nil : trimmed }
}
