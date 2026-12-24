import Foundation

// Wire projections from packages/core/src/types.ts and migrations 001–007.
public enum TripRole: String, Codable, CaseIterable, Sendable {
    case owner
    case organizer
    case traveler
    case viewer
}

public enum TripKind: String, Codable, CaseIterable, Sendable {
    case personal
    case family
    case business
    case romantic
    case group
    case event
}

public enum BagStatus: String, Codable, CaseIterable, Sendable {
    case need
    case considering
    case own
    case ordered
    case shipped
    case delivered
}

public enum ShipmentStatus: String, Codable, CaseIterable, Sendable {
    case orderPlaced = "order_placed"
    case preparing
    case shipped
    case inTransit = "in_transit"
    case outForDelivery = "out_for_delivery"
    case delivered
    case delayed
    case exception
    case returned
}

public enum ThemeStatus: String, Codable, CaseIterable, Sendable {
    case proposed
    case voting
    case approved
}

public enum VoteTarget: String, Codable, CaseIterable, Sendable {
    case theme
    case outfit
}

public enum CommentTarget: String, Codable, CaseIterable, Sendable {
    case photo
    case theme
    case outfit
    case trip
}

public enum ReactionTarget: String, Codable, CaseIterable, Sendable {
    case photo
    case comment
    case outfit
    case theme
}

public enum ChatKind: String, Codable, CaseIterable, Sendable {
    case message
    case system
}

public struct Profile: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let displayName: String
    public let avatarUrl: String?
    public let homeLocation: String?
    public let shirtSize: String?
    public let pantsSize: String?
    public let dressSize: String?
    public let shoeSize: String?
    public let preferredFit: String?
    public let genderNeutral: Bool
    public let favoriteColors: String?
    public let stylePrefs: String?
    public let travelPrefs: String?
    public let accessibilityNotes: String?
    public let careNotes: String?

    public init(
        id: UUID,
        displayName: String,
        avatarUrl: String? = nil,
        homeLocation: String? = nil,
        shirtSize: String? = nil,
        pantsSize: String? = nil,
        dressSize: String? = nil,
        shoeSize: String? = nil,
        preferredFit: String? = nil,
        genderNeutral: Bool,
        favoriteColors: String? = nil,
        stylePrefs: String? = nil,
        travelPrefs: String? = nil,
        accessibilityNotes: String? = nil,
        careNotes: String? = nil
    ) {
        self.id = id
        self.displayName = displayName
        self.avatarUrl = avatarUrl
        self.homeLocation = homeLocation
        self.shirtSize = shirtSize
        self.pantsSize = pantsSize
        self.dressSize = dressSize
        self.shoeSize = shoeSize
        self.preferredFit = preferredFit
        self.genderNeutral = genderNeutral
        self.favoriteColors = favoriteColors
        self.stylePrefs = stylePrefs
        self.travelPrefs = travelPrefs
        self.accessibilityNotes = accessibilityNotes
        self.careNotes = careNotes
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case displayName = "display_name"
        case avatarUrl = "avatar_url"
        case homeLocation = "home_location"
        case shirtSize = "shirt_size"
        case pantsSize = "pants_size"
        case dressSize = "dress_size"
        case shoeSize = "shoe_size"
        case preferredFit = "preferred_fit"
        case genderNeutral = "gender_neutral"
        case favoriteColors = "favorite_colors"
        case stylePrefs = "style_prefs"
        case travelPrefs = "travel_prefs"
        case accessibilityNotes = "accessibility_notes"
        case careNotes = "care_notes"
    }
}

public struct Trip: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let ownerID: UUID
    public let name: String
    public let tripType: TripKind
    public let city: String
    public let region: String
    public let country: String
    public let lodgingType: String?
    public let lodgingName: String?
    public let address: String?
    public let departLocation: String?
    public let transport: String?
    public let startDate: LocalDate
    public let endDate: LocalDate
    public let travelersCount: Int
    public let laundryAvailable: Bool
    public let lat: Double?
    public let lon: Double?
    public let notes: String?
    public let isDemo: Bool
    public let createdAt: DatabaseTimestamp

    public init(
        id: UUID,
        ownerID: UUID,
        name: String,
        tripType: TripKind,
        city: String,
        region: String,
        country: String,
        lodgingType: String? = nil,
        lodgingName: String? = nil,
        address: String? = nil,
        departLocation: String? = nil,
        transport: String? = nil,
        startDate: LocalDate,
        endDate: LocalDate,
        travelersCount: Int,
        laundryAvailable: Bool,
        lat: Double? = nil,
        lon: Double? = nil,
        notes: String? = nil,
        isDemo: Bool,
        createdAt: DatabaseTimestamp
    ) {
        self.id = id
        self.ownerID = ownerID
        self.name = name
        self.tripType = tripType
        self.city = city
        self.region = region
        self.country = country
        self.lodgingType = lodgingType
        self.lodgingName = lodgingName
        self.address = address
        self.departLocation = departLocation
        self.transport = transport
        self.startDate = startDate
        self.endDate = endDate
        self.travelersCount = travelersCount
        self.laundryAvailable = laundryAvailable
        self.lat = lat
        self.lon = lon
        self.notes = notes
        self.isDemo = isDemo
        self.createdAt = createdAt
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case ownerID = "owner_id"
        case name
        case tripType = "trip_type"
        case city
        case region
        case country
        case lodgingType = "lodging_type"
        case lodgingName = "lodging_name"
        case address
        case departLocation = "depart_location"
        case transport
        case startDate = "start_date"
        case endDate = "end_date"
        case travelersCount = "travelers_count"
        case laundryAvailable = "laundry_available"
        case lat
        case lon
        case notes
        case isDemo = "is_demo"
        case createdAt = "created_at"
    }
}

public struct TripStop: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let tripID: UUID
    public let name: String
    public let city: String
    public let region: String
    public let country: String
    public let arriveDate: LocalDate?
    public let departDate: LocalDate?
    public let lat: Double?
    public let lon: Double?
    public let sort: Int

    public init(
        id: UUID,
        tripID: UUID,
        name: String,
        city: String,
        region: String,
        country: String,
        arriveDate: LocalDate? = nil,
        departDate: LocalDate? = nil,
        lat: Double? = nil,
        lon: Double? = nil,
        sort: Int
    ) {
        self.id = id
        self.tripID = tripID
        self.name = name
        self.city = city
        self.region = region
        self.country = country
        self.arriveDate = arriveDate
        self.departDate = departDate
        self.lat = lat
        self.lon = lon
        self.sort = sort
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case tripID = "trip_id"
        case name
        case city
        case region
        case country
        case arriveDate = "arrive_date"
        case departDate = "depart_date"
        case lat
        case lon
        case sort
    }
}

public struct TripMember: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let tripID: UUID
    public let userID: UUID?
    public let name: String
    public let email: String?
    public let role: TripRole
    public let color: String
    public let joined: Bool

    public init(
        id: UUID,
        tripID: UUID,
        userID: UUID? = nil,
        name: String,
        email: String? = nil,
        role: TripRole,
        color: String,
        joined: Bool
    ) {
        self.id = id
        self.tripID = tripID
        self.userID = userID
        self.name = name
        self.email = email
        self.role = role
        self.color = color
        self.joined = joined
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case tripID = "trip_id"
        case userID = "user_id"
        case name
        case email
        case role
        case color
        case joined
    }
}

public struct Activity: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let tripID: UUID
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

    public init(
        id: UUID,
        tripID: UUID,
        name: String,
        kind: String,
        date: LocalDate? = nil,
        startTime: String? = nil,
        endTime: String? = nil,
        location: String? = nil,
        dressCode: String? = nil,
        setting: String,
        intensity: String,
        equipment: String? = nil,
        notes: String? = nil
    ) {
        self.id = id
        self.tripID = tripID
        self.name = name
        self.kind = kind
        self.date = date
        self.startTime = startTime
        self.endTime = endTime
        self.location = location
        self.dressCode = dressCode
        self.setting = setting
        self.intensity = intensity
        self.equipment = equipment
        self.notes = notes
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case tripID = "trip_id"
        case name
        case kind
        case date
        case startTime = "start_time"
        case endTime = "end_time"
        case location
        case dressCode = "dress_code"
        case setting
        case intensity
        case equipment
        case notes
    }
}

public struct PackingItem: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let tripID: UUID
    public let memberID: UUID?
    public let name: String
    public let category: String
    public let qty: Int
    public let required: Bool
    public let packed: Bool
    public let status: BagStatus
    public let day: LocalDate?
    public let activityID: UUID?
    public let lastMinute: Bool
    public let notes: String?
    public let photoPath: String?
    public let externalImageUrl: String?
    public let productUrl: String?
    public let store: String?
    public let estPrice: Double?
    public let createdBy: String?
    public let createdAt: DatabaseTimestamp

    public init(
        id: UUID,
        tripID: UUID,
        memberID: UUID? = nil,
        name: String,
        category: String,
        qty: Int,
        required: Bool,
        packed: Bool,
        status: BagStatus,
        day: LocalDate? = nil,
        activityID: UUID? = nil,
        lastMinute: Bool,
        notes: String? = nil,
        photoPath: String? = nil,
        externalImageUrl: String? = nil,
        productUrl: String? = nil,
        store: String? = nil,
        estPrice: Double? = nil,
        createdBy: String? = nil,
        createdAt: DatabaseTimestamp
    ) {
        self.id = id
        self.tripID = tripID
        self.memberID = memberID
        self.name = name
        self.category = category
        self.qty = qty
        self.required = required
        self.packed = packed
        self.status = status
        self.day = day
        self.activityID = activityID
        self.lastMinute = lastMinute
        self.notes = notes
        self.photoPath = photoPath
        self.externalImageUrl = externalImageUrl
        self.productUrl = productUrl
        self.store = store
        self.estPrice = estPrice
        self.createdBy = createdBy
        self.createdAt = createdAt
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case tripID = "trip_id"
        case memberID = "member_id"
        case name
        case category
        case qty
        case required
        case packed
        case status
        case day
        case activityID = "activity_id"
        case lastMinute = "last_minute"
        case notes
        case photoPath = "photo_path"
        case externalImageUrl = "external_image_url"
        case productUrl = "product_url"
        case store
        case estPrice = "est_price"
        case createdBy = "created_by"
        case createdAt = "created_at"
    }
}

public struct Outfit: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let tripID: UUID
    public let memberID: UUID
    public let date: LocalDate
    public let title: String
    public let topItem: String?
    public let bottomItem: String?
    public let shoes: String?
    public let outerwear: String?
    public let accessories: String?
    public let notes: String?
    public let productLinks: String?
    public let photoPath: String?
    public let externalImageUrl: String?
    public let chosen: Bool
    public let approved: Bool
    public let createdBy: String?

    public init(
        id: UUID,
        tripID: UUID,
        memberID: UUID,
        date: LocalDate,
        title: String,
        topItem: String? = nil,
        bottomItem: String? = nil,
        shoes: String? = nil,
        outerwear: String? = nil,
        accessories: String? = nil,
        notes: String? = nil,
        productLinks: String? = nil,
        photoPath: String? = nil,
        externalImageUrl: String? = nil,
        chosen: Bool,
        approved: Bool,
        createdBy: String? = nil
    ) {
        self.id = id
        self.tripID = tripID
        self.memberID = memberID
        self.date = date
        self.title = title
        self.topItem = topItem
        self.bottomItem = bottomItem
        self.shoes = shoes
        self.outerwear = outerwear
        self.accessories = accessories
        self.notes = notes
        self.productLinks = productLinks
        self.photoPath = photoPath
        self.externalImageUrl = externalImageUrl
        self.chosen = chosen
        self.approved = approved
        self.createdBy = createdBy
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case tripID = "trip_id"
        case memberID = "member_id"
        case date
        case title
        case topItem = "top_item"
        case bottomItem = "bottom_item"
        case shoes
        case outerwear
        case accessories
        case notes
        case productLinks = "product_links"
        case photoPath = "photo_path"
        case externalImageUrl = "external_image_url"
        case chosen
        case approved
        case createdBy = "created_by"
    }
}

public struct Theme: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let tripID: UUID
    public let name: String
    public let date: LocalDate?
    public let description: String?
    public let colors: String?
    public let dressCode: String?
    public let suggestedClothing: String?
    public let requiredAccessories: String?
    public let status: ThemeStatus
    public let createdBy: String?

    public init(
        id: UUID,
        tripID: UUID,
        name: String,
        date: LocalDate? = nil,
        description: String? = nil,
        colors: String? = nil,
        dressCode: String? = nil,
        suggestedClothing: String? = nil,
        requiredAccessories: String? = nil,
        status: ThemeStatus,
        createdBy: String? = nil
    ) {
        self.id = id
        self.tripID = tripID
        self.name = name
        self.date = date
        self.description = description
        self.colors = colors
        self.dressCode = dressCode
        self.suggestedClothing = suggestedClothing
        self.requiredAccessories = requiredAccessories
        self.status = status
        self.createdBy = createdBy
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case tripID = "trip_id"
        case name
        case date
        case description
        case colors
        case dressCode = "dress_code"
        case suggestedClothing = "suggested_clothing"
        case requiredAccessories = "required_accessories"
        case status
        case createdBy = "created_by"
    }
}

public struct Vote: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let tripID: UUID
    public let targetKind: VoteTarget
    public let targetID: UUID
    public let userID: UUID

    public init(
        id: UUID,
        tripID: UUID,
        targetKind: VoteTarget,
        targetID: UUID,
        userID: UUID
    ) {
        self.id = id
        self.tripID = tripID
        self.targetKind = targetKind
        self.targetID = targetID
        self.userID = userID
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case tripID = "trip_id"
        case targetKind = "target_kind"
        case targetID = "target_id"
        case userID = "user_id"
    }
}

public struct Photo: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let tripID: UUID
    public let memberID: UUID?
    public let uploadedBy: String?
    public let uploaderName: String
    public let storagePath: String?
    public let externalUrl: String?
    public let caption: String?
    public let date: LocalDate?
    public let activityID: UUID?
    public let kind: String
    public let approved: Bool
    public let createdAt: DatabaseTimestamp

    public init(
        id: UUID,
        tripID: UUID,
        memberID: UUID? = nil,
        uploadedBy: String? = nil,
        uploaderName: String,
        storagePath: String? = nil,
        externalUrl: String? = nil,
        caption: String? = nil,
        date: LocalDate? = nil,
        activityID: UUID? = nil,
        kind: String,
        approved: Bool,
        createdAt: DatabaseTimestamp
    ) {
        self.id = id
        self.tripID = tripID
        self.memberID = memberID
        self.uploadedBy = uploadedBy
        self.uploaderName = uploaderName
        self.storagePath = storagePath
        self.externalUrl = externalUrl
        self.caption = caption
        self.date = date
        self.activityID = activityID
        self.kind = kind
        self.approved = approved
        self.createdAt = createdAt
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case tripID = "trip_id"
        case memberID = "member_id"
        case uploadedBy = "uploaded_by"
        case uploaderName = "uploader_name"
        case storagePath = "storage_path"
        case externalUrl = "external_url"
        case caption
        case date
        case activityID = "activity_id"
        case kind
        case approved
        case createdAt = "created_at"
    }
}

public struct CommentRow: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let tripID: UUID
    public let targetKind: CommentTarget
    public let targetID: UUID?
    public let authorID: UUID?
    public let authorName: String
    public let body: String
    public let createdAt: DatabaseTimestamp

    public init(
        id: UUID,
        tripID: UUID,
        targetKind: CommentTarget,
        targetID: UUID? = nil,
        authorID: UUID? = nil,
        authorName: String,
        body: String,
        createdAt: DatabaseTimestamp
    ) {
        self.id = id
        self.tripID = tripID
        self.targetKind = targetKind
        self.targetID = targetID
        self.authorID = authorID
        self.authorName = authorName
        self.body = body
        self.createdAt = createdAt
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case tripID = "trip_id"
        case targetKind = "target_kind"
        case targetID = "target_id"
        case authorID = "author_id"
        case authorName = "author_name"
        case body
        case createdAt = "created_at"
    }
}

public struct Reaction: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let tripID: UUID
    public let targetKind: ReactionTarget
    public let targetID: UUID
    public let userID: UUID
    public let emoji: String

    public init(
        id: UUID,
        tripID: UUID,
        targetKind: ReactionTarget,
        targetID: UUID,
        userID: UUID,
        emoji: String
    ) {
        self.id = id
        self.tripID = tripID
        self.targetKind = targetKind
        self.targetID = targetID
        self.userID = userID
        self.emoji = emoji
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case tripID = "trip_id"
        case targetKind = "target_kind"
        case targetID = "target_id"
        case userID = "user_id"
        case emoji
    }
}

public struct Shipment: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let tripID: UUID
    public let memberID: UUID?
    public let packingItemID: UUID?
    public let carrier: String
    public let trackingNumber: String?
    public let trackingUrl: String?
    public let retailer: String?
    public let orderNumber: String?
    public let status: ShipmentStatus
    public let etaDate: LocalDate?
    public let lastScan: String?
    public let lastScanAt: DatabaseTimestamp?
    public let createdAt: DatabaseTimestamp

    public init(
        id: UUID,
        tripID: UUID,
        memberID: UUID? = nil,
        packingItemID: UUID? = nil,
        carrier: String,
        trackingNumber: String? = nil,
        trackingUrl: String? = nil,
        retailer: String? = nil,
        orderNumber: String? = nil,
        status: ShipmentStatus,
        etaDate: LocalDate? = nil,
        lastScan: String? = nil,
        lastScanAt: DatabaseTimestamp? = nil,
        createdAt: DatabaseTimestamp
    ) {
        self.id = id
        self.tripID = tripID
        self.memberID = memberID
        self.packingItemID = packingItemID
        self.carrier = carrier
        self.trackingNumber = trackingNumber
        self.trackingUrl = trackingUrl
        self.retailer = retailer
        self.orderNumber = orderNumber
        self.status = status
        self.etaDate = etaDate
        self.lastScan = lastScan
        self.lastScanAt = lastScanAt
        self.createdAt = createdAt
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case tripID = "trip_id"
        case memberID = "member_id"
        case packingItemID = "packing_item_id"
        case carrier
        case trackingNumber = "tracking_number"
        case trackingUrl = "tracking_url"
        case retailer
        case orderNumber = "order_number"
        case status
        case etaDate = "eta_date"
        case lastScan = "last_scan"
        case lastScanAt = "last_scan_at"
        case createdAt = "created_at"
    }
}

public struct NotificationRow: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let userID: UUID
    public let tripID: UUID?
    public let kind: String
    public let title: String
    public let body: String?
    public let readAt: DatabaseTimestamp?
    public let createdAt: DatabaseTimestamp

    public init(
        id: UUID,
        userID: UUID,
        tripID: UUID? = nil,
        kind: String,
        title: String,
        body: String? = nil,
        readAt: DatabaseTimestamp? = nil,
        createdAt: DatabaseTimestamp
    ) {
        self.id = id
        self.userID = userID
        self.tripID = tripID
        self.kind = kind
        self.title = title
        self.body = body
        self.readAt = readAt
        self.createdAt = createdAt
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case userID = "user_id"
        case tripID = "trip_id"
        case kind
        case title
        case body
        case readAt = "read_at"
        case createdAt = "created_at"
    }
}

public struct FeedEntry: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let tripID: UUID
    public let actorName: String
    public let kind: String
    public let message: String
    public let createdAt: DatabaseTimestamp

    public init(
        id: UUID,
        tripID: UUID,
        actorName: String,
        kind: String,
        message: String,
        createdAt: DatabaseTimestamp
    ) {
        self.id = id
        self.tripID = tripID
        self.actorName = actorName
        self.kind = kind
        self.message = message
        self.createdAt = createdAt
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case tripID = "trip_id"
        case actorName = "actor_name"
        case kind
        case message
        case createdAt = "created_at"
    }
}

public struct ChatMessage: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let tripID: UUID
    public let authorID: UUID?
    public let authorName: String
    public let body: String
    public let kind: ChatKind
    public let createdAt: DatabaseTimestamp

    public init(
        id: UUID,
        tripID: UUID,
        authorID: UUID? = nil,
        authorName: String,
        body: String,
        kind: ChatKind,
        createdAt: DatabaseTimestamp
    ) {
        self.id = id
        self.tripID = tripID
        self.authorID = authorID
        self.authorName = authorName
        self.body = body
        self.kind = kind
        self.createdAt = createdAt
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case tripID = "trip_id"
        case authorID = "author_id"
        case authorName = "author_name"
        case body
        case kind
        case createdAt = "created_at"
    }
}

public struct WeatherDay: Codable, Equatable, Sendable {
    public let date: LocalDate
    public let tMax: Double?
    public let tMin: Double?
    public let precipProb: Double?
    public let windMax: Double?
    public let code: Int?

    public init(
        date: LocalDate,
        tMax: Double? = nil,
        tMin: Double? = nil,
        precipProb: Double? = nil,
        windMax: Double? = nil,
        code: Int? = nil
    ) {
        self.date = date
        self.tMax = tMax
        self.tMin = tMin
        self.precipProb = precipProb
        self.windMax = windMax
        self.code = code
    }

}

public struct ProductResult: Codable, Equatable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let brand: String?
    public let imageUrl: String?
    public let price: Double?
    public let originalPrice: Double?
    public let discountPercent: Double?
    public let store: String?
    public let shippingCost: Double?
    public let deliveryEstimate: String?
    public let inStock: Bool?
    public let rating: Double?
    public let reviewCount: Int?
    public let url: String?
    public let checkedAt: DatabaseTimestamp

    public init(
        id: String,
        name: String,
        brand: String? = nil,
        imageUrl: String? = nil,
        price: Double? = nil,
        originalPrice: Double? = nil,
        discountPercent: Double? = nil,
        store: String? = nil,
        shippingCost: Double? = nil,
        deliveryEstimate: String? = nil,
        inStock: Bool? = nil,
        rating: Double? = nil,
        reviewCount: Int? = nil,
        url: String? = nil,
        checkedAt: DatabaseTimestamp
    ) {
        self.id = id
        self.name = name
        self.brand = brand
        self.imageUrl = imageUrl
        self.price = price
        self.originalPrice = originalPrice
        self.discountPercent = discountPercent
        self.store = store
        self.shippingCost = shippingCost
        self.deliveryEstimate = deliveryEstimate
        self.inStock = inStock
        self.rating = rating
        self.reviewCount = reviewCount
        self.url = url
        self.checkedAt = checkedAt
    }

}

