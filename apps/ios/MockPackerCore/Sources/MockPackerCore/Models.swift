/// Trip data as stored in Supabase (see packages/core/src/types.ts). Only the
/// fields this app uses are listed; decoding ignores the rest.

public enum TripKind: String, Codable, Sendable {
    case personal, family, business, romantic, group, event
}

public enum TripRole: String, Codable, Sendable {
    case owner, organizer, traveler, viewer
}

public enum BagStatus: String, Codable, Sendable, CaseIterable {
    case need, considering, own, ordered, shipped, delivered

    public var label: String { rawValue.capitalized }
    public var stillToBuy: Bool { self == .need || self == .considering }
}

public enum ShipmentStatus: String, Codable, Sendable {
    case orderPlaced = "order_placed"
    case preparing, shipped
    case inTransit = "in_transit"
    case outForDelivery = "out_for_delivery"
    case delivered, delayed, exception, returned
}

public struct Trip: Codable, Sendable, Identifiable {
    public let id: String
    public var name: String
    public var city: String
    public var startDate: CalendarDay
    public var endDate: CalendarDay

    public init(id: String, name: String, city: String, startDate: CalendarDay, endDate: CalendarDay) {
        self.id = id
        self.name = name
        self.city = city
        self.startDate = startDate
        self.endDate = endDate
    }
}

public struct TripMember: Codable, Sendable, Identifiable, Hashable {
    public let id: String
    public var name: String
    public var role: TripRole

    public init(id: String, name: String, role: TripRole) {
        self.id = id
        self.name = name
        self.role = role
    }
}

public struct Activity: Codable, Sendable, Identifiable {
    public let id: String
    public var name: String
    public var kind: String
    public var date: CalendarDay?
    /// `HH:mm`, local to the destination.
    public var startTime: String?
    public var location: String?
    public var dressCode: String?
    public var setting: String
    public var intensity: String

    public init(
        id: String, name: String, kind: String, date: CalendarDay?, startTime: String?, location: String?,
        dressCode: String?, setting: String, intensity: String
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.date = date
        self.startTime = startTime
        self.location = location
        self.dressCode = dressCode
        self.setting = setting
        self.intensity = intensity
    }
}

public struct PackingItem: Codable, Sendable, Identifiable {
    public let id: String
    /// Nil means the item is shared by the group.
    public var memberId: String?
    public var name: String
    public var category: String
    public var qty: Int
    public var required: Bool
    public var packed: Bool
    public var status: BagStatus
    public var day: CalendarDay?
    public var activityId: String?
    public var lastMinute: Bool
    public var notes: String?

    public init(
        id: String, memberId: String?, name: String, category: String, qty: Int = 1, required: Bool = true,
        packed: Bool, status: BagStatus = .own, day: CalendarDay? = nil, activityId: String? = nil,
        lastMinute: Bool = false, notes: String? = nil
    ) {
        self.id = id
        self.memberId = memberId
        self.name = name
        self.category = category
        self.qty = qty
        self.required = required
        self.packed = packed
        self.status = status
        self.day = day
        self.activityId = activityId
        self.lastMinute = lastMinute
        self.notes = notes
    }
}

public struct Outfit: Codable, Sendable, Identifiable {
    public let id: String
    public var memberId: String
    public var date: CalendarDay
    public var title: String
    public var topItem: String?
    public var bottomItem: String?
    public var shoes: String?
    public var chosen: Bool

    public init(
        id: String, memberId: String, date: CalendarDay, title: String, topItem: String?, bottomItem: String?,
        shoes: String?, chosen: Bool
    ) {
        self.id = id
        self.memberId = memberId
        self.date = date
        self.title = title
        self.topItem = topItem
        self.bottomItem = bottomItem
        self.shoes = shoes
        self.chosen = chosen
    }

    public var pieces: [String] { [topItem, bottomItem, shoes].compactMap(\.self).filter { !$0.isEmpty } }
}

public struct Theme: Codable, Sendable, Identifiable {
    public let id: String
    public var name: String
    public var date: CalendarDay?
    public var colors: String?
    public var dressCode: String?
    public var requiredAccessories: String?

    public init(id: String, name: String, date: CalendarDay?, colors: String?, dressCode: String?, requiredAccessories: String?) {
        self.id = id
        self.name = name
        self.date = date
        self.colors = colors
        self.dressCode = dressCode
        self.requiredAccessories = requiredAccessories
    }
}

public struct Shipment: Codable, Sendable, Identifiable {
    public let id: String
    public var packingItemId: String?
    public var carrier: String
    public var retailer: String?
    public var status: ShipmentStatus
    public var etaDate: CalendarDay?

    public init(id: String, packingItemId: String?, carrier: String, retailer: String?, status: ShipmentStatus, etaDate: CalendarDay?) {
        self.id = id
        self.packingItemId = packingItemId
        self.carrier = carrier
        self.retailer = retailer
        self.status = status
        self.etaDate = etaDate
    }
}

/// One day of forecast, in °F, percent and mph. Nil means no forecast yet.
public struct WeatherDay: Codable, Sendable {
    public var date: CalendarDay
    public var tMax: Double?
    public var tMin: Double?
    public var precipProb: Double?
    public var windMax: Double?

    public init(date: CalendarDay, tMax: Double?, tMin: Double?, precipProb: Double?, windMax: Double?) {
        self.date = date
        self.tMax = tMax
        self.tMin = tMin
        self.precipProb = precipProb
        self.windMax = windMax
    }
}

/// Rounds halves up, as JavaScript's Math.round does, so both apps show the same number.
func rounded(_ value: Double) -> Int { Int((value + 0.5).rounded(.down)) }
