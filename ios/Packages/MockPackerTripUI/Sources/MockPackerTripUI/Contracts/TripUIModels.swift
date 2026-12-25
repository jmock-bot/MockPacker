import Foundation
import MockPackerCore
import MockPackerUIStyle

// MARK: - Domain Enums (Aligned to packages/core/src/types.ts & migrations 001–007)

public enum TripKind: String, Codable, Sendable, CaseIterable, Hashable {
    case personal
    case family
    case business
    case romantic
    case group
    case event

    public var systemImage: String {
        switch self {
        case .personal: return "person"
        case .family: return "figure.2.and.child.holdinghands"
        case .business: return "briefcase"
        case .romantic: return "heart"
        case .group: return "person.3"
        case .event: return "sparkles"
        }
    }

    public var displayName: String {
        rawValue.capitalized
    }
}

public enum TripRole: String, Codable, Sendable, CaseIterable, Hashable {
    case owner
    case organizer
    case traveler
    case viewer

    public var canOrganize: Bool {
        self == .owner || self == .organizer
    }

    public var canContribute: Bool {
        self != .viewer
    }

    public var displayName: String {
        switch self {
        case .owner: return "Trip Owner"
        case .organizer: return "Organizer"
        case .traveler: return "Traveler"
        case .viewer: return "Viewer"
        }
    }
}

public enum BagStatus: String, Codable, Sendable, CaseIterable, Hashable {
    case need
    case considering
    case own
    case ordered
    case shipped
    case delivered

    public var label: String {
        rawValue.capitalized
    }

    public var isStillToBuy: Bool {
        self == .need || self == .considering
    }

    public var chipTone: MPChipTone {
        switch self {
        case .need: return .danger
        case .considering: return .info
        case .own: return .neutral
        case .ordered, .shipped: return .warning
        case .delivered: return .success
        }
    }
}

public enum ShipmentStatus: String, Codable, Sendable, CaseIterable, Hashable {
    case orderPlaced = "order_placed"
    case preparing
    case shipped
    case inTransit = "in_transit"
    case outForDelivery = "out_for_delivery"
    case delivered
    case delayed
    case exception
    case returned

    public var isProblem: Bool {
        self == .delayed || self == .exception
    }

    public var isDelivered: Bool {
        self == .delivered
    }
}

public enum ThemeStatus: String, Codable, Sendable, Hashable {
    case proposed
    case voting
    case approved
}

// MARK: - Packing Categories (Exact 20-category order from packages/core/src/statuses.ts)

public enum PackingCategoryCatalog: Sendable {
    public static let ordered: [String] = [
        "Travel documents",
        "Clothing",
        "Shoes",
        "Outerwear",
        "Undergarments",
        "Toiletries",
        "Grooming",
        "Medication",
        "Electronics",
        "Chargers",
        "Work equipment",
        "Entertainment",
        "Food and snacks",
        "Children's items",
        "Outdoor equipment",
        "Sports equipment",
        "Emergency supplies",
        "Destination-specific",
        "Activity-specific",
        "Other",
    ]

    public static func sortRank(for category: String) -> Int {
        ordered.firstIndex(of: category) ?? ordered.count
    }
}

// MARK: - View-Layer DTOs
// CONTRACT SEAM: These DTOs mirror `packages/core/src/types.ts` (post-006/007).
// Once `MockPackerContracts` (#14) merges to `ios/integration`, the host app adapts
// `MockPackerContracts` types to these models (or maps directly in its adapter).

public struct TripSummary: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let ownerId: String
    public var name: String
    public var tripType: TripKind
    public var city: String
    public var region: String
    public var country: String
    public var startDate: String // YYYY-MM-DD (destination calendar date)
    public var endDate: String   // YYYY-MM-DD
    public var isDemo: Bool
    public var travelersCount: Int

    public init(
        id: String,
        ownerId: String = "",
        name: String,
        tripType: TripKind = .group,
        city: String,
        region: String = "",
        country: String = "United States",
        startDate: String,
        endDate: String,
        isDemo: Bool = false,
        travelersCount: Int = 1
    ) {
        self.id = id
        self.ownerId = ownerId
        self.name = name
        self.tripType = tripType
        self.city = city
        self.region = region
        self.country = country
        self.startDate = startDate
        self.endDate = endDate
        self.isDemo = isDemo
        self.travelersCount = travelersCount
    }

    public var locationLabel: String {
        [city, region]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
    }
}

public struct TripMemberSummary: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let userId: String?
    public var name: String
    public var email: String?
    public var role: TripRole
    public var colorHex: String
    public var joined: Bool

    public init(
        id: String,
        userId: String? = nil,
        name: String,
        email: String? = nil,
        role: TripRole,
        colorHex: String = "#0e7490",
        joined: Bool = true
    ) {
        self.id = id
        self.userId = userId
        self.name = name
        self.email = email
        self.role = role
        self.colorHex = colorHex
        self.joined = joined
    }
}

public struct TripActivitySummary: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public var name: String
    public var kind: String
    public var date: String?
    public var dressCode: String?

    public init(
        id: String,
        name: String,
        kind: String = "custom",
        date: String? = nil,
        dressCode: String? = nil
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.date = date
        self.dressCode = dressCode
    }
}

public struct TripThemeSummary: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public var name: String
    public var date: String?
    public var status: ThemeStatus

    public init(id: String, name: String, date: String? = nil, status: ThemeStatus = .proposed) {
        self.id = id
        self.name = name
        self.date = date
        self.status = status
    }
}

public struct TripOutfitSummary: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public var memberId: String
    public var date: String
    public var chosen: Bool

    public init(id: String, memberId: String, date: String, chosen: Bool) {
        self.id = id
        self.memberId = memberId
        self.date = date
        self.chosen = chosen
    }
}

public struct TripShipmentSummary: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public var packingItemId: String?
    public var carrier: String
    public var retailer: String?
    public var status: ShipmentStatus
    public var etaDate: String?

    public init(
        id: String,
        packingItemId: String? = nil,
        carrier: String,
        retailer: String? = nil,
        status: ShipmentStatus,
        etaDate: String? = nil
    ) {
        self.id = id
        self.packingItemId = packingItemId
        self.carrier = carrier
        self.retailer = retailer
        self.status = status
        self.etaDate = etaDate
    }
}

public struct TripWeatherSummary: Identifiable, Equatable, Hashable, Sendable {
    public var id: String { date }
    public let date: String
    public let tMax: Double?
    public let tMin: Double?
    public let precipProb: Double?
    public let weatherCode: Int?

    public init(
        date: String,
        tMax: Double? = nil,
        tMin: Double? = nil,
        precipProb: Double? = nil,
        weatherCode: Int? = nil
    ) {
        self.date = date
        self.tMax = tMax
        self.tMin = tMin
        self.precipProb = precipProb
        self.weatherCode = weatherCode
    }

    public var hasForecast: Bool {
        tMax != nil && tMin != nil
    }

    public var systemImage: String {
        guard let code = weatherCode else { return "calendar" }
        switch code {
        case 0: return "sun.max.fill"
        case 1...2: return "cloud.sun.fill"
        case 3: return "cloud.fill"
        case 4...48: return "cloud.fog.fill"
        case 49...67: return "cloud.rain.fill"
        case 68...77: return "snowflake"
        case 78...82: return "cloud.heavyrain.fill"
        case 83...86: return "snowflake"
        default: return "cloud.bolt.rain.fill"
        }
    }
}

public struct TripFeedSummary: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let actorName: String
    public let kind: String
    public let message: String
    public let createdAt: Date

    public init(id: String, actorName: String, kind: String, message: String, createdAt: Date) {
        self.id = id
        self.actorName = actorName
        self.kind = kind
        self.message = message
        self.createdAt = createdAt
    }

    public var systemImage: String {
        switch kind {
        case "packed": return "checkmark.circle"
        case "comment": return "bubble.left"
        case "photo": return "camera"
        case "outfit": return "tshirt"
        case "purchase": return "cart"
        case "shipping": return "shippingbox"
        case "theme": return "paintpalette"
        case "member": return "person.2"
        default: return "sparkles"
        }
    }
}

public struct PackingItemModel: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let tripId: String
    public var memberId: String?
    public var name: String
    public var category: String
    public var qty: Int
    public var required: Bool
    public var packed: Bool
    public var status: BagStatus
    public var day: String?
    public var activityId: String?
    public var lastMinute: Bool
    public var notes: String?
    public var store: String?
    public var estPrice: Double?
    public var productUrl: String?

    public init(
        id: String,
        tripId: String,
        memberId: String? = nil,
        name: String,
        category: String = "Clothing",
        qty: Int = 1,
        required: Bool = true,
        packed: Bool = false,
        status: BagStatus = .own,
        day: String? = nil,
        activityId: String? = nil,
        lastMinute: Bool = false,
        notes: String? = nil,
        store: String? = nil,
        estPrice: Double? = nil,
        productUrl: String? = nil
    ) {
        self.id = id
        self.tripId = tripId
        self.memberId = memberId
        self.name = name
        self.category = category
        self.qty = max(1, min(qty, 99))
        self.required = required
        self.packed = packed
        self.status = status
        self.day = day
        self.activityId = activityId
        self.lastMinute = lastMinute
        self.notes = notes
        self.store = store
        self.estPrice = estPrice
        self.productUrl = productUrl
    }
}

/// Editable draft payload passed when creating or updating a packing item.
public struct PackingItemDraft: Equatable, Sendable {
    public var name: String
    public var category: String
    public var qty: Int
    public var memberId: String?
    public var status: BagStatus
    public var required: Bool
    public var lastMinute: Bool
    public var day: String?
    public var activityId: String?
    public var store: String?
    public var estPrice: Double?
    public var productUrl: String?
    public var notes: String?

    public init(
        name: String = "",
        category: String = "Clothing",
        qty: Int = 1,
        memberId: String? = nil,
        status: BagStatus = .own,
        required: Bool = true,
        lastMinute: Bool = false,
        day: String? = nil,
        activityId: String? = nil,
        store: String? = nil,
        estPrice: Double? = nil,
        productUrl: String? = nil,
        notes: String? = nil
    ) {
        self.name = name
        self.category = category
        self.qty = max(1, min(qty, 99))
        self.memberId = memberId
        self.status = status
        self.required = required
        self.lastMinute = lastMinute
        self.day = day
        self.activityId = activityId
        self.store = store
        self.estPrice = estPrice
        self.productUrl = productUrl
        self.notes = notes
    }

    public init(from item: PackingItemModel) {
        self.init(
            name: item.name,
            category: item.category,
            qty: item.qty,
            memberId: item.memberId,
            status: item.status,
            required: item.required,
            lastMinute: item.lastMinute,
            day: item.day,
            activityId: item.activityId,
            store: item.store,
            estPrice: item.estPrice,
            productUrl: item.productUrl,
            notes: item.notes
        )
    }
}

/// Per-item sync state surfaced on checklist rows during offline / optimistic edits.
public enum PackingItemSyncState: Equatable, Sendable {
    case synced
    case pending
    case failed(String)
}

// MARK: - Readiness Snapshot

public struct ReadinessAlertItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let tone: MPBannerTone
    public let text: String

    public init(id: String = UUID().uuidString, tone: MPBannerTone, text: String) {
        self.id = id
        self.tone = tone
        self.text = text
    }
}

public struct TravelerPackingProgress: Identifiable, Equatable, Sendable {
    public var id: String { member.id }
    public let member: TripMemberSummary
    public let packed: Int
    public let total: Int
    public let percent: Int

    public init(member: TripMemberSummary, packed: Int, total: Int, percent: Int) {
        self.member = member
        self.packed = packed
        self.total = total
        self.percent = percent
    }
}

public struct TripReadinessBreakdown: Equatable, Sendable {
    public let packing: Int
    public let shopping: Int
    public let shipping: Int
    public let documents: Int
    public let outfits: Int
    public let activityPrep: Int

    public init(
        packing: Int,
        shopping: Int,
        shipping: Int,
        documents: Int,
        outfits: Int,
        activityPrep: Int
    ) {
        self.packing = packing
        self.shopping = shopping
        self.shipping = shipping
        self.documents = documents
        self.outfits = outfits
        self.activityPrep = activityPrep
    }
}

public struct TripReadinessSnapshot: Equatable, Sendable {
    public let overall: Int
    public let breakdown: TripReadinessBreakdown
    public let alerts: [ReadinessAlertItem]
    public let perTraveler: [TravelerPackingProgress]

    public init(
        overall: Int,
        breakdown: TripReadinessBreakdown,
        alerts: [ReadinessAlertItem],
        perTraveler: [TravelerPackingProgress]
    ) {
        self.overall = overall
        self.breakdown = breakdown
        self.alerts = alerts
        self.perTraveler = perTraveler
    }
}

/// Complete active-trip payload rendered by `TripHomeView` and `PackingListView`.
public struct TripDetailSnapshot: Equatable, Sendable {
    public var trip: TripSummary
    public var currentUserRole: TripRole
    public var currentMemberId: String?
    public var members: [TripMemberSummary]
    public var activities: [TripActivitySummary]
    public var items: [PackingItemModel]
    public var outfits: [TripOutfitSummary]
    public var themes: [TripThemeSummary]
    public var shipments: [TripShipmentSummary]
    public var weather: [TripWeatherSummary]
    public var feed: [TripFeedSummary]

    public init(
        trip: TripSummary,
        currentUserRole: TripRole = .viewer,
        currentMemberId: String? = nil,
        members: [TripMemberSummary] = [],
        activities: [TripActivitySummary] = [],
        items: [PackingItemModel] = [],
        outfits: [TripOutfitSummary] = [],
        themes: [TripThemeSummary] = [],
        shipments: [TripShipmentSummary] = [],
        weather: [TripWeatherSummary] = [],
        feed: [TripFeedSummary] = []
    ) {
        self.trip = trip
        self.currentUserRole = currentUserRole
        self.currentMemberId = currentMemberId
        self.members = members
        self.activities = activities
        self.items = items
        self.outfits = outfits
        self.themes = themes
        self.shipments = shipments
        self.weather = weather
        self.feed = feed
    }

    public var readiness: TripReadinessSnapshot {
        TripReadinessPresentation.compute(snapshot: self)
    }

    public var tripDays: [String] {
        TripDateFormatting.eachDay(from: trip.startDate, to: trip.endDate)
    }
}

// MARK: - Date, URL & Readiness Presentation Helpers

public enum TripDateFormatting: Sendable {
    /// Parses `YYYY-MM-DD` strictly as a local calendar day (matching PR #24's timezone fix).
    public static func localDate(from iso: String, calendar: Calendar = .current) -> Date? {
        let parts = iso.split(separator: "-")
        guard parts.count == 3,
              let year = Int(parts[0]),
              let month = Int(parts[1]),
              let day = Int(parts[2])
        else { return nil }
        return calendar.date(from: DateComponents(year: year, month: month, day: day))
    }

    /// Calendar-day delta between today and `iso` (0 on departure day, negative after departure).
    public static func daysUntil(_ iso: String, relativeTo now: Date = Date(), calendar: Calendar = .current) -> Int? {
        guard let target = localDate(from: iso, calendar: calendar) else { return nil }
        let startToday = calendar.startOfDay(for: now)
        let startTarget = calendar.startOfDay(for: target)
        return calendar.dateComponents([.day], from: startToday, to: startTarget).day
    }

    public static func eachDay(from startISO: String, to endISO: String, calendar: Calendar = .current) -> [String] {
        guard let start = localDate(from: startISO, calendar: calendar),
              let end = localDate(from: endISO, calendar: calendar),
              start <= end
        else { return [] }
        var days: [String] = []
        var cursor = start
        while cursor <= end && days.count < 60 {
            let comps = calendar.dateComponents([.year, .month, .day], from: cursor)
            if let y = comps.year, let m = comps.month, let d = comps.day {
                days.append(String(format: "%04d-%02d-%02d", y, m, d))
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }
        return days
    }

    public static func shortDate(_ iso: String, includeYear: Bool = false) -> String {
        guard let date = localDate(from: iso) else { return iso }
        if includeYear {
            return date.formatted(.dateTime.month(.abbreviated).day().year())
        }
        return date.formatted(.dateTime.month(.abbreviated).day())
    }

    public static func weekdayShort(_ iso: String) -> String {
        guard let date = localDate(from: iso) else { return iso }
        return date.formatted(.dateTime.weekday(.abbreviated))
    }

    public static func dateRange(start: String, end: String) -> String {
        "\(shortDate(start)) – \(shortDate(end))"
    }

    public static func relativeTime(from date: Date, relativeTo now: Date = Date()) -> String {
        if abs(date.timeIntervalSince(now)) < 45 {
            return "just now"
        }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: now)
    }

    /// Enforces `http`/`https` scheme allowlisting (matching `src/lib/safeUrl.ts` & migration 007).
    public static func validatedWebURL(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let components = URLComponents(string: trimmed),
              let scheme = components.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = components.host,
              !host.isEmpty
        else {
            return nil
        }
        return trimmed
    }

    public static let invalidLinkMessage = "Enter a full web address starting with https:// or http://."
}

/// Trip Readiness from `MockPackerCore`, which shares its golden tests with the web app.
public enum TripReadinessPresentation: Sendable {
    private struct Traveler: TravelerFacts {
        let member: TripMemberSummary
        var id: String { member.id }
        var role: String { member.role.rawValue }
    }

    public static func compute(snapshot: TripDetailSnapshot, now: Date = Date()) -> TripReadinessSnapshot {
        let result = computeReadiness(
            startDate: snapshot.trip.startDate,
            items: snapshot.items.map {
                ItemFacts(
                    id: $0.id, member_id: $0.memberId, category: $0.category, required: $0.required,
                    packed: $0.packed, status: $0.status.rawValue, activity_id: $0.activityId
                )
            },
            shipments: snapshot.shipments.map {
                ShipmentFacts(
                    status: $0.status.rawValue, retailer: $0.retailer, carrier: $0.carrier,
                    eta_date: $0.etaDate, packing_item_id: $0.packingItemId
                )
            },
            outfits: snapshot.outfits.map { OutfitFacts(date: $0.date, chosen: $0.chosen) },
            themes: snapshot.themes.map { ThemeFacts(name: $0.name, date: $0.date) },
            // Readiness doesn't use intensity or setting.
            activities: snapshot.activities.map {
                ActivityFacts(kind: $0.kind, dress_code: $0.dressCode, intensity: "low", setting: "mixed", date: $0.date)
            },
            members: snapshot.members.map(Traveler.init),
            today: todayIso(now)
        )
        return TripReadinessSnapshot(
            overall: result.overall,
            breakdown: TripReadinessBreakdown(
                packing: result.breakdown.packing,
                shopping: result.breakdown.shopping,
                shipping: result.breakdown.shipping,
                documents: result.breakdown.documents,
                outfits: result.breakdown.outfits,
                activityPrep: result.breakdown.activityPrep
            ),
            alerts: result.alerts.enumerated().map { index, alert in
                ReadinessAlertItem(id: "alert-\(index)", tone: alert.tone == "rose" ? .danger : .warning, text: alert.text)
            },
            perTraveler: result.perTraveler.map {
                TravelerPackingProgress(member: $0.member.member, packed: $0.packed, total: $0.total, percent: $0.pct)
            }
        )
    }
}
