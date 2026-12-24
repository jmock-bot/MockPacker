/// Builds a starter packing list and outfit advice from trip facts. Same rules as
/// packages/core/src/packing.ts; both are tested against the same expected results.

public struct TripFacts: Codable, Sendable {
    public var tripType: TripKind
    public var transport: String?
    public var lodgingType: String?
    public var laundryAvailable: Bool
    public var days: Int
    public var international: Bool

    public init(tripType: TripKind, transport: String?, lodgingType: String?, laundryAvailable: Bool, days: Int, international: Bool) {
        self.tripType = tripType
        self.transport = transport
        self.lodgingType = lodgingType
        self.laundryAvailable = laundryAvailable
        self.days = days
        self.international = international
    }
}

public struct PlannedActivity: Codable, Sendable {
    public var kind: String
    public var dressCode: String?

    public init(kind: String, dressCode: String?) {
        self.kind = kind
        self.dressCode = dressCode
    }
}

public struct GeneratedItem: Codable, Sendable, Equatable {
    public var name: String
    public var category: String
    public var qty: Int
    /// True for one per traveler, false for one shared by the group.
    public var perTraveler: Bool
    public var required: Bool
    public var status: BagStatus
    public var lastMinute: Bool
    public var notes: String?
    public var activityKind: String?
}

public func generatePackingList(trip: TripFacts, activities: [PlannedActivity], weather: [WeatherDay] = []) -> [GeneratedItem] {
    var items: [GeneratedItem] = []
    let kinds = Set(activities.map(\.kind))
    let dressCodes = Set(activities.compactMap { $0.dressCode?.lowercased() })
    let days = max(1, trip.days)
    let wearDays = trip.laundryAvailable ? min(days, 5) : days

    func has(_ wanted: String...) -> Bool { wanted.contains(where: kinds.contains) }
    func cap(_ n: Int, _ limit: Int) -> Int { max(1, min(n, limit)) }
    func roundedUp(_ n: Int, by size: Int) -> Int { (n + size - 1) / size }
    func add(
        _ name: String, _ category: String, qty: Int = 1, shared: Bool = false, required: Bool = true,
        status: BagStatus = .own, lastMinute: Bool = false, notes: String? = nil, activity: String? = nil
    ) {
        guard !items.contains(where: { $0.name == name }) else { return }
        items.append(GeneratedItem(
            name: name, category: category, qty: qty, perTraveler: !shared, required: required, status: status,
            lastMinute: lastMinute, notes: notes, activityKind: activity
        ))
    }

    // Travel documents
    add(trip.international ? "Passport" : "Driver’s license / ID", "Travel documents", lastMinute: true)
    if trip.international {
        add("Visa / entry documents (if required)", "Travel documents", required: false, lastMinute: true)
    }
    if trip.transport == "flight" {
        add("Boarding passes (mobile or printed)", "Travel documents", lastMinute: true)
    }
    if trip.transport == "cruise" || trip.lodgingType == "cruise" {
        add("Cruise boarding documents", "Travel documents", lastMinute: true)
    }
    add("Lodging confirmation", "Travel documents", shared: true)
    add("Travel insurance details", "Travel documents", shared: true, required: false)
    if trip.tripType == .business {
        add("Business cards", "Work equipment", required: false)
    }

    // Clothing, scaled by trip length & laundry
    add("Tops / shirts", "Clothing", qty: cap(wearDays + 1, 10))
    add("Bottoms (pants / shorts / skirts)", "Clothing", qty: cap(roundedUp(wearDays, by: 2) + 1, 6))
    add("Sleepwear", "Clothing", qty: cap(roundedUp(days, by: 3), 3))
    add("Underwear", "Undergarments", qty: cap(days + 1, 12))
    add("Socks", "Undergarments", qty: cap(days + 1, 12))
    add("Everyday walking shoes", "Shoes")

    // Weather-driven outerwear
    let minTemp = weather.compactMap(\.tMin).min()
    let maxRain = max(0, weather.compactMap(\.precipProb).max() ?? 0)
    if let minTemp, minTemp < 45 {
        add("Warm coat", "Outerwear", notes: "Lows near \(rounded(minTemp))°F")
    } else if let minTemp, minTemp < 62 {
        add("Light jacket or sweater", "Outerwear", notes: "Cool evenings around \(rounded(minTemp))°F")
    }
    if maxRain >= 35 {
        add("Rain jacket or travel umbrella", "Outerwear", notes: "Rain chance up to \(rounded(maxRain))%")
    }
    if weather.contains(where: { ($0.tMax ?? -.infinity) >= 78 }) {
        add("Sunglasses", "Destination-specific", required: false)
        add("Sunscreen", "Toiletries", shared: true, status: .need)
    }

    // Toiletries / grooming / medication
    add("Toiletry kit (toothbrush, toothpaste, deodorant)", "Toiletries", lastMinute: true, notes: trip.transport == "flight" ? "Carry-on liquids ≤ 3.4 oz / 100 ml" : nil)
    add("Hair care / grooming", "Grooming", required: false, lastMinute: true)
    add("Personal medications", "Medication", lastMinute: true, notes: "In carry-on, original containers")

    // Electronics
    add("Phone charger", "Chargers", lastMinute: true)
    add("Portable power bank", "Electronics", shared: true, required: false)
    if trip.international {
        add("Power adapter (international)", "Electronics", shared: true, status: .need)
    }
    if trip.tripType == .business || has("business", "conference") {
        add("Laptop + charger", "Work equipment", lastMinute: true)
    }

    // Transport
    if trip.transport == "flight" {
        add("Luggage tags", "Other", required: false)
        add("Packing cubes", "Other", required: false)
        add("Headphones for the flight", "Entertainment", required: false, lastMinute: true)
    }
    if trip.transport == "car" || has("road_trip") {
        add("Car snacks + drinks", "Food and snacks", shared: true, required: false, status: .need, lastMinute: true)
        add("Car phone charger", "Chargers", shared: true, required: false, lastMinute: true)
    }

    // Lodging
    if trip.lodgingType == "campground" || has("camping") {
        add("Tent + stakes", "Outdoor equipment", shared: true, activity: "camping")
        add("Sleeping bags", "Outdoor equipment", activity: "camping")
        add("Headlamp / flashlight", "Outdoor equipment", activity: "camping")
    }
    if trip.lodgingType == "rental" && trip.laundryAvailable {
        add("Laundry detergent pods", "Other", shared: true, required: false, status: .need)
    }

    // Activity-specific
    if has("beach", "pool", "cruise_day") {
        add("Swimsuit", "Clothing", qty: has("beach") && has("pool") ? 2 : 1, activity: "beach")
        add("Beach towel / cover-up", "Activity-specific", required: false, activity: "beach")
        add("Sandals / flip-flops", "Shoes", activity: "beach")
        add("Sunscreen (reef-safe)", "Toiletries", shared: true, status: .need, activity: "beach")
    }
    if has("hiking", "outdoor") {
        add("Hiking shoes / trail runners", "Shoes", activity: "hiking")
        add("Daypack + water bottle", "Outdoor equipment", activity: "hiking")
        add("Bug spray", "Toiletries", shared: true, required: false, status: .need, activity: "hiking")
    }
    if has("golf") {
        add("Golf clubs + glove + polo", "Sports equipment", activity: "golf")
    }
    if has("skiing") {
        add("Ski jacket + snow pants", "Outerwear", activity: "skiing")
        add("Base layers + gloves + goggles", "Sports equipment", activity: "skiing")
    }
    if has("exercise", "theme_park", "sporting_event") {
        add("Athletic wear + sneakers", "Clothing", qty: cap(roundedUp(days, by: 2), 4), required: false, activity: "exercise")
    }
    if has("wedding", "formal_dinner") || dressCodes.contains("formal") {
        add("Formal outfit (suit / dress)", "Clothing", notes: "Garment bag recommended", activity: "formal_dinner")
        add("Dress shoes", "Shoes", activity: "formal_dinner")
    }
    if has("business", "conference") || dressCodes.contains("business") {
        add("Business attire", "Clothing", qty: cap(roundedUp(days, by: 2), 4), activity: "business")
    }
    if has("photography") {
        add("Camera + memory cards", "Electronics", shared: true, required: false, activity: "photography")
    }
    if has("concert", "nightlife") {
        add("Going-out outfit", "Clothing", required: false, activity: "nightlife")
    }

    // Kids / group extras
    if trip.tripType == .family {
        add("Kids’ entertainment (tablet, books, games)", "Children's items", shared: true, required: false, lastMinute: true)
        add("Kids’ snacks", "Children's items", shared: true, required: false, status: .need, lastMinute: true)
    }

    // Always
    add("First-aid kit", "Emergency supplies", shared: true)
    add("Reusable water bottle", "Other", required: false)

    return items
}

public struct OutfitAdvice: Codable, Sendable, Equatable {
    public var headline: String
    public var pieces: [String]
    public var notes: [String]
}

/// Suggests what to wear on one day from its weather, plans and group theme.
/// `otherOutfits` are the traveler's picks for other days, listed to avoid repeats.
public func recommendOutfit(weather: WeatherDay?, activities: [Activity], theme: Theme?, otherOutfits: [Outfit]) -> OutfitAdvice {
    var pieces: [String] = []
    var notes: [String] = []
    let dressCodes = Set(activities.compactMap { $0.dressCode?.lowercased() })
    let kinds = Set(activities.map(\.kind))

    var headline = "Casual and comfortable"
    if let theme {
        headline = "Theme day: \(theme.name)"
        if let colors = theme.colors, !colors.isEmpty { pieces.append("Palette: \(colors)") }
        if let dressCode = theme.dressCode, !dressCode.isEmpty { pieces.append(dressCode) }
        if let accessories = theme.requiredAccessories, !accessories.isEmpty { notes.append("Accessories: \(accessories)") }
    } else if dressCodes.contains("formal") {
        headline = "Formal evening"
        pieces += ["Suit or formal dress", "Dress shoes", "Light layer for indoors"]
    } else if dressCodes.contains("business") {
        headline = "Business ready"
        pieces += ["Business attire", "Comfortable dress shoes"]
    } else if kinds.contains("beach") || kinds.contains("pool") {
        headline = "Swim + sun day"
        pieces += ["Swimsuit + cover-up", "Sandals", "Hat + sunglasses"]
    } else if activities.contains(where: { $0.intensity == "high" }) {
        headline = "Built to move"
        pieces += ["Athletic wear", "Supportive sneakers"]
    } else {
        pieces += ["Comfortable top + bottoms", "Walking shoes"]
    }

    if let low = weather?.tMin, let high = weather?.tMax {
        notes.append("Forecast \(rounded(low))–\(rounded(high))°F")
        if low < 55 { pieces.append("Warm layer for the morning/evening") }
        if high >= 85 { notes.append("Hot afternoon — light, breathable fabrics") }
    }
    if let rain = weather?.precipProb, rain >= 40 { pieces.append("Rain jacket or umbrella") }
    if let wind = weather?.windMax, wind >= 20 { notes.append("Windy — skip loose hats and light skirts") }
    if activities.contains(where: { $0.setting != "indoor" }) { notes.append("Mostly outdoors — sunscreen before you head out") }

    var planned: [String] = []
    for piece in otherOutfits.flatMap(\.pieces) where !planned.contains(piece) { planned.append(piece) }
    if !planned.isEmpty { notes.append("Already planned on other days: " + planned.prefix(3).joined(separator: ", ")) }

    if kinds.contains("sightseeing") || kinds.contains("theme_park") {
        notes.append("Lots of walking — comfort over fashion for shoes")
    }
    return OutfitAdvice(headline: headline, pieces: pieces, notes: notes)
}
