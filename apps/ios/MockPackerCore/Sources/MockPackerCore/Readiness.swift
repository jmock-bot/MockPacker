/// Trip readiness: one score, its parts, what could go wrong, and progress per
/// traveler. Same rules as packages/core/src/readiness.ts.
public struct Readiness: Sendable {
    public struct Parts: Sendable, Equatable, Codable {
        public var packing, shopping, shipping, documents, outfits, activityPrep: Int
    }

    public struct Alert: Sendable, Equatable, Codable {
        public enum Tone: String, Sendable, Codable {
            case urgent = "rose"
            case warning = "amber"
        }
        public var tone: Tone
        public var text: String
    }

    public struct Progress: Sendable, Identifiable {
        public var member: TripMember
        public var packed: Int
        public var total: Int
        public var percent: Int
        public var id: String { member.id }
    }

    public let overall: Int
    public let parts: Parts
    public let alerts: [Alert]
    public let travelers: [Progress]

    public init(
        today: CalendarDay, trip: Trip, items: [PackingItem], shipments: [Shipment], outfits: [Outfit],
        themes: [Theme], activities: [Activity], members: [TripMember]
    ) {
        let untilDeparture = today.days(until: trip.startDate)
        let required = items.filter(\.required)
        let toBuy = items.filter(\.status.stillToBuy)
        let documents = items.filter { $0.category == "Travel documents" }
        let forActivities = items.filter { $0.activityId != nil }

        // Each traveler needs a chosen outfit for every themed or formal date.
        let keyDates = Set(
            themes.compactMap(\.date)
                + activities.filter { $0.dressCode == "formal" || $0.dressCode == "themed" }.compactMap(\.date)
        )
        let outfitsNeeded = keyDates.count * max(1, members.count)
        let outfitsChosen = outfits.filter { $0.chosen && keyDates.contains($0.date) }.count

        parts = Parts(
            packing: percent(required.filter(\.packed).count, of: required.count),
            shopping: percent(items.count - toBuy.count, of: items.count),
            shipping: percent(shipments.filter { $0.status == .delivered }.count, of: shipments.count),
            documents: percent(documents.filter(\.packed).count, of: documents.count),
            outfits: percent(min(outfitsChosen, outfitsNeeded), of: outfitsNeeded),
            activityPrep: percent(
                forActivities.filter { $0.packed || $0.status == .own || $0.status == .delivered }.count,
                of: forActivities.count
            )
        )

        var score = Double(parts.packing) * 0.35
        score += Double(parts.shopping) * 0.2
        score += Double(parts.shipping) * 0.15
        score += Double(parts.documents) * 0.1
        score += Double(parts.outfits) * 0.1
        score += Double(parts.activityPrep) * 0.1
        overall = min(100, max(0, rounded(score)))

        var alerts = shipments.compactMap { $0.alert(today: today, departure: trip.startDate) }
        let untracked = items.filter { item in
            item.status == .ordered && !shipments.contains { $0.packingItemId == item.id }
        }.count
        if untracked > 0 {
            alerts.append(Alert(tone: .warning, text: "\(untracked) ordered item\(untracked > 1 ? "s have" : " has") no tracking added"))
        }
        if !toBuy.isEmpty, untilDeparture <= 7 {
            alerts.append(Alert(
                tone: untilDeparture <= 3 ? .urgent : .warning,
                text: "\(toBuy.count) item\(toBuy.count > 1 ? "s" : "") still need to be bought and departure is \(untilDeparture) day\(untilDeparture == 1 ? "" : "s") away"
            ))
        }
        if !documents.isEmpty, parts.documents < 100, untilDeparture <= 5 {
            alerts.append(Alert(tone: .warning, text: "Travel documents are not all packed yet"))
        }
        self.alerts = alerts

        travelers = members.filter { $0.role != .viewer }.map { member in
            let mine = items.filter { $0.memberId == member.id }
            let packed = mine.filter(\.packed).count
            return Progress(member: member, packed: packed, total: mine.count, percent: percent(packed, of: mine.count))
        }
    }
}

/// Nothing to do counts as done.
private func percent(_ done: Int, of total: Int) -> Int {
    total == 0 ? 100 : rounded(Double(done) / Double(total) * 100)
}

private extension Shipment {
    func alert(today: CalendarDay, departure: CalendarDay) -> Readiness.Alert? {
        let sender = retailer ?? carrier.uppercased()
        switch status {
        case .delivered:
            return nil
        case .delayed, .exception:
            let problem = status == .delayed ? "delayed" : "showing an exception"
            let eta = etaDate.map { " — ETA \($0)" } ?? ""
            return .init(tone: .urgent, text: "Shipment from \(sender) is \(problem)\(eta)")
        default:
            guard let etaDate else { return nil }
            if etaDate >= departure {
                return .init(tone: .urgent, text: "A \(sender) shipment may not arrive before departure (ETA \(etaDate))")
            }
            if today.days(until: etaDate) >= today.days(until: departure) - 2 {
                return .init(tone: .warning, text: "A \(sender) delivery is cutting it close (ETA \(etaDate))")
            }
            return nil
        }
    }
}
