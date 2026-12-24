import Foundation

/// Clients send only mutable fields. Identity and trip IDs come from authenticated scope.
public struct MemberDraft: Encodable, Sendable {
    public let name: String
    public let email: String?
    public let role: TripRole
    public let color: String
    public init(name: String, email: String? = nil, role: TripRole, color: String) {
        self.name = name; self.email = email; self.role = role; self.color = color
    }
}

public struct PackingItemDraft: Encodable, Sendable {
    public let name: String
    public let category: String
    public let qty: Int
    public let required: Bool
    public let packed: Bool
    public let status: BagStatus
    public let memberID: UUID?
    public let day: LocalDate?
    public let activityID: UUID?
    public let lastMinute: Bool
    public let notes: String?
    public let productURL: String?
    public let store: String?
    public let estPrice: Double?
    public init(name: String, category: String, qty: Int = 1, required: Bool = true,
                packed: Bool = false, status: BagStatus = .need, memberID: UUID? = nil,
                day: LocalDate? = nil, activityID: UUID? = nil, lastMinute: Bool = false, notes: String? = nil,
                productURL: String? = nil, store: String? = nil, estPrice: Double? = nil) {
        self.name = name; self.category = category; self.qty = qty; self.required = required
        self.packed = packed; self.status = status; self.memberID = memberID; self.day = day
        self.activityID = activityID; self.lastMinute = lastMinute; self.notes = notes
        self.productURL = productURL; self.store = store; self.estPrice = estPrice
    }
    private enum CodingKeys: String, CodingKey {
        case name, category, qty, required, packed, status, memberID = "member_id", day
        case activityID = "activity_id", lastMinute = "last_minute", notes
        case productURL = "product_url", store, estPrice = "est_price"
    }
}

/// Explicit three-way update lets the UI clear a nullable field without clearing others.
public enum FieldChange<Value: Encodable & Sendable>: Sendable {
    case unchanged, set(Value), clear
}
extension KeyedEncodingContainer {
    mutating func change<T: Encodable & Sendable>(_ value: FieldChange<T>, forKey key: Key) throws {
        switch value {
        case .unchanged: break
        case .set(let field): try encode(field, forKey: key)
        case .clear: try encodeNil(forKey: key)
        }
    }
}
public struct PackingItemPatch: Encodable, Sendable {
    public var name: String?
    public var category: String?
    public var qty: Int?
    public var required: Bool?
    public var packed: Bool?
    public var status: BagStatus?
    public var lastMinute: Bool?
    public var memberID: FieldChange<UUID>
    public var day: FieldChange<LocalDate>
    public var activityID: FieldChange<UUID>
    public var notes: FieldChange<String>
    public var productURL: FieldChange<String>
    public var store: FieldChange<String>
    public var estPrice: FieldChange<Double>
    public init(name: String? = nil, category: String? = nil, qty: Int? = nil, required: Bool? = nil,
                packed: Bool? = nil, status: BagStatus? = nil, lastMinute: Bool? = nil,
                memberID: FieldChange<UUID> = .unchanged, day: FieldChange<LocalDate> = .unchanged,
                activityID: FieldChange<UUID> = .unchanged, notes: FieldChange<String> = .unchanged,
                productURL: FieldChange<String> = .unchanged, store: FieldChange<String> = .unchanged,
                estPrice: FieldChange<Double> = .unchanged) {
        self.name = name; self.category = category; self.qty = qty; self.required = required
        self.packed = packed; self.status = status; self.lastMinute = lastMinute
        self.memberID = memberID; self.day = day; self.activityID = activityID; self.notes = notes
        self.productURL = productURL; self.store = store; self.estPrice = estPrice
    }
    private enum CodingKeys: String, CodingKey {
        case name, category, qty, required, packed, status, lastMinute = "last_minute"
        case memberID = "member_id", day, activityID = "activity_id", notes
        case productURL = "product_url", store, estPrice = "est_price"
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(name, forKey: .name); try c.encodeIfPresent(category, forKey: .category)
        try c.encodeIfPresent(qty, forKey: .qty); try c.encodeIfPresent(required, forKey: .required)
        try c.encodeIfPresent(packed, forKey: .packed); try c.encodeIfPresent(status, forKey: .status)
        try c.encodeIfPresent(lastMinute, forKey: .lastMinute)
        try c.change(memberID, forKey: .memberID); try c.change(day, forKey: .day)
        try c.change(activityID, forKey: .activityID); try c.change(notes, forKey: .notes)
        try c.change(productURL, forKey: .productURL); try c.change(store, forKey: .store)
        try c.change(estPrice, forKey: .estPrice)
    }
}
public struct TripDraft: Codable, Sendable {
    public let name: String
    public let tripType: TripKind
    public let city: String
    public let region: String
    public let country: String
    public let startDate: LocalDate
    public let endDate: LocalDate
    public let travelersCount: Int
    public let laundryAvailable: Bool
    public let lodgingType: String?
    public let lodgingName: String?
    public let address: String?
    public let departLocation: String?
    public let transport: String?
    public let lat: Double?
    public let lon: Double?
    public let notes: String?
    public init(name: String, tripType: TripKind, city: String, region: String, country: String,
                startDate: LocalDate, endDate: LocalDate, travelersCount: Int, laundryAvailable: Bool = false,
                lodgingType: String? = nil, lodgingName: String? = nil, address: String? = nil,
                departLocation: String? = nil, transport: String? = nil, lat: Double? = nil,
                lon: Double? = nil, notes: String? = nil) {
        self.name = name; self.tripType = tripType; self.city = city; self.region = region; self.country = country
        self.startDate = startDate; self.endDate = endDate; self.travelersCount = travelersCount
        self.laundryAvailable = laundryAvailable; self.lodgingType = lodgingType; self.lodgingName = lodgingName
        self.address = address; self.departLocation = departLocation; self.transport = transport
        self.lat = lat; self.lon = lon; self.notes = notes
    }
    private enum CodingKeys: String, CodingKey {
        case name, tripType = "trip_type", city, region, country, startDate = "start_date", endDate = "end_date"
        case travelersCount = "travelers_count", laundryAvailable = "laundry_available"
        case lodgingType = "lodging_type", lodgingName = "lodging_name", address
        case departLocation = "depart_location", transport, lat, lon, notes
    }
}
public struct ActivityDraft: Encodable, Sendable {
    public let name: String
    public let kind: String
    public let date: LocalDate?
    public let startTime: String?
    public let endTime: String?
    public let location: String?
    public let dressCode: String?
    public let setting: String
    public let intensity: String
    public let equipment: String?
    public let notes: String?
    public init(name: String, kind: String, date: LocalDate? = nil, startTime: String? = nil,
                endTime: String? = nil, location: String? = nil, dressCode: String? = nil,
                setting: String, intensity: String, equipment: String? = nil, notes: String? = nil) {
        self.name = name; self.kind = kind; self.date = date; self.startTime = startTime; self.endTime = endTime
        self.location = location; self.dressCode = dressCode; self.setting = setting; self.intensity = intensity
        self.equipment = equipment; self.notes = notes
    }
    private enum CodingKeys: String, CodingKey {
        case name, kind, date, startTime = "start_time", endTime = "end_time"
        case location, dressCode = "dress_code", setting, intensity, equipment, notes
    }
}
public struct CreateTripRequest: Encodable, Sendable {
    public let requestID: UUID
    public let trip: TripDraft
    public let members: [MemberDraft]
    public let activities: [ActivityDraft]
    public let packingItems: [PackingItemDraft]
    public let importedChat: [ImportedLine]
    public init(requestID: UUID, trip: TripDraft, members: [MemberDraft], activities: [ActivityDraft],
                packingItems: [PackingItemDraft], importedChat: [ImportedLine] = []) {
        self.requestID = requestID; self.trip = trip; self.members = members; self.activities = activities
        self.packingItems = packingItems; self.importedChat = importedChat
    }
    private enum CodingKeys: String, CodingKey {
        case requestID = "request_id", trip, members, activities, packingItems = "packing_items"
        case importedChat = "imported_chat"
    }
}
