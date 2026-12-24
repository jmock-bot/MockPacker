import Foundation

public struct TripFacts: Codable, Sendable {
  public let trip_type: String
  public let transport: String?
  public let lodging_type: String?
  public let country: String
  public let laundry_available: Bool
  public let days: Int
  public let international: Bool
  public init(
    trip_type: String, transport: String? = nil, lodging_type: String? = nil, country: String,
    laundry_available: Bool, days: Int, international: Bool
  ) {
    self.trip_type = trip_type
    self.transport = transport
    self.lodging_type = lodging_type
    self.country = country
    self.laundry_available = laundry_available
    self.days = days
    self.international = international
  }
}

public struct ActivityFacts: Codable, Sendable {
  public let kind: String
  public let dress_code: String?
  public let intensity: String
  public let setting: String
  public let date: String?
  public init(
    kind: String, dress_code: String? = nil, intensity: String, setting: String, date: String? = nil
  ) {
    self.kind = kind
    self.dress_code = dress_code
    self.intensity = intensity
    self.setting = setting
    self.date = date
  }
}

public struct WeatherFacts: Codable, Sendable {
  public let tMin: Double?
  public let tMax: Double?
  public let precipProb: Double?
  public let windMax: Double?
  public init(
    tMin: Double? = nil, tMax: Double? = nil, precipProb: Double? = nil, windMax: Double? = nil
  ) {
    self.tMin = tMin
    self.tMax = tMax
    self.precipProb = precipProb
    self.windMax = windMax
  }
}

public struct GeneratedItem: Codable, Sendable {
  public let name: String
  public let category: String
  public let qty: Int
  public let perTraveler: Bool
  public let required: Bool
  public let status: String
  public let last_minute: Bool
  public let notes: String?
  public let activityKind: String?
}

func rounded(_ value: Double) -> Int { Int(exactly: floor(value + 0.5)) ?? 0 }
public func generatePackingList(
  _ trip: TripFacts, activities: [ActivityFacts], weather: [WeatherFacts] = []
) -> [GeneratedItem] {
  var items = [GeneratedItem]()
  let kinds = Set(activities.map(\.kind))
  let dressCodes = Set(activities.compactMap { $0.dress_code?.lowercased() })
  func has(_ names: String...) -> Bool { names.contains(where: kinds.contains) }
  // All quantities saturate by day twelve.
  let days = min(12, max(1, trip.days))
  let wearDays = trip.laundry_available ? min(days, 5) : days
  func cap(_ n: Int, _ limit: Int) -> Int { min(n, limit) }
  func add(
    _ name: String, _ category: String, qty: Int = 1, perTraveler: Bool = true,
    required: Bool = true, status: String = "own", last_minute: Bool = false, notes: String? = nil,
    activityKind: String? = nil
  ) {
    guard !items.contains(where: { $0.name == name }) else { return }
    items.append(
      .init(
        name: name, category: category, qty: qty, perTraveler: perTraveler, required: required,
        status: status, last_minute: last_minute, notes: notes, activityKind: activityKind))
  }
  /* ── Travel documents ── */
  add(
    trip.international ? "Passport" : "Driver’s license / ID", "Travel documents", last_minute: true
  )
  if trip.international {
    add(
      "Visa / entry documents (if required)", "Travel documents", required: false, last_minute: true
    )
  }
  if trip.transport == "flight" {
    add("Boarding passes (mobile or printed)", "Travel documents", last_minute: true)
  }
  if trip.transport == "cruise" || trip.lodging_type == "cruise" {
    add("Cruise boarding documents", "Travel documents", last_minute: true)
  }
  add("Lodging confirmation", "Travel documents", perTraveler: false)
  add("Travel insurance details", "Travel documents", perTraveler: false, required: false)
  if trip.trip_type == "business" {
    add("Business cards", "Work equipment", required: false)
  }

  /* ── Clothing, scaled by trip length & laundry ── */
  add("Tops / shirts", "Clothing", qty: cap(wearDays + 1, 10))
  add("Bottoms (pants / shorts / skirts)", "Clothing", qty: cap(((wearDays + 1) / 2) + 1, 6))
  add("Sleepwear", "Clothing", qty: cap(((days + 2) / 3), 3))
  add("Underwear", "Undergarments", qty: cap(days + 1, 12))
  add("Socks", "Undergarments", qty: cap(days + 1, 12))
  add("Everyday walking shoes", "Shoes")

  /* ── Weather-driven outerwear ── */
  let minTemp = weather.compactMap(\.tMin).min()
  let maxRain = weather.compactMap(\.precipProb).max() ?? 0
  if let minTemp, minTemp < 45 {
    add("Warm coat", "Outerwear", notes: "Lows near \(rounded(minTemp))°F")
  } else if let minTemp, minTemp < 62 {
    add("Light jacket or sweater", "Outerwear", notes: "Cool evenings around \(rounded(minTemp))°F")
  }
  if maxRain >= 35 {
    add(
      "Rain jacket or travel umbrella", "Outerwear", notes: "Rain chance up to \(rounded(maxRain))%"
    )
  }
  if weather.contains(where: { ($0.tMax ?? 0) >= 78 }) {
    add("Sunglasses", "Destination-specific", required: false)
    add("Sunscreen", "Toiletries", perTraveler: false, status: "need")
  }

  /* ── Toiletries / grooming / medication ── */
  add(
    "Toiletry kit (toothbrush, toothpaste, deodorant)", "Toiletries", last_minute: true,
    notes: trip.transport == "flight" ? "Carry-on liquids ≤ 3.4 oz / 100 ml" : nil)
  add("Hair care / grooming", "Grooming", required: false, last_minute: true)
  add(
    "Personal medications", "Medication", last_minute: true,
    notes: "In carry-on, original containers")

  /* ── Electronics ── */
  add("Phone charger", "Chargers", last_minute: true)
  add("Portable power bank", "Electronics", perTraveler: false, required: false)
  if trip.international {
    add("Power adapter (international)", "Electronics", perTraveler: false, status: "need")
  }
  if trip.trip_type == "business" || has("business", "conference") {
    add("Laptop + charger", "Work equipment", last_minute: true)
  }

  /* ── Transport ── */
  if trip.transport == "flight" {
    add("Luggage tags", "Other", required: false)
    add("Packing cubes", "Other", required: false)
    add("Headphones for the flight", "Entertainment", required: false, last_minute: true)
  }
  if trip.transport == "car" || has("road_trip") {
    add(
      "Car snacks + drinks", "Food and snacks", perTraveler: false, required: false, status: "need",
      last_minute: true)
    add("Car phone charger", "Chargers", perTraveler: false, required: false, last_minute: true)
  }

  /* ── Lodging ── */
  if trip.lodging_type == "campground" || has("camping") {
    add("Tent + stakes", "Outdoor equipment", perTraveler: false, activityKind: "camping")
    add("Sleeping bags", "Outdoor equipment", activityKind: "camping")
    add("Headlamp / flashlight", "Outdoor equipment", activityKind: "camping")
  }
  if trip.lodging_type == "rental" && trip.laundry_available {
    add("Laundry detergent pods", "Other", perTraveler: false, required: false, status: "need")
  }

  /* ── Activity-specific ── */
  if has("beach", "pool", "cruise_day") {
    add("Swimsuit", "Clothing", qty: has("beach") && has("pool") ? 2 : 1, activityKind: "beach")
    add("Beach towel / cover-up", "Activity-specific", required: false, activityKind: "beach")
    add("Sandals / flip-flops", "Shoes", activityKind: "beach")
    add(
      "Sunscreen (reef-safe)", "Toiletries", perTraveler: false, status: "need",
      activityKind: "beach")
  }
  if has("hiking", "outdoor") {
    add("Hiking shoes / trail runners", "Shoes", activityKind: "hiking")
    add("Daypack + water bottle", "Outdoor equipment", activityKind: "hiking")
    add(
      "Bug spray", "Toiletries", perTraveler: false, required: false, status: "need",
      activityKind: "hiking")
  }
  if has("golf") {
    add("Golf clubs + glove + polo", "Sports equipment", activityKind: "golf")
  }
  if has("skiing") {
    add("Ski jacket + snow pants", "Outerwear", activityKind: "skiing")
    add("Base layers + gloves + goggles", "Sports equipment", activityKind: "skiing")
  }
  if has("exercise", "theme_park", "sporting_event") {
    add(
      "Athletic wear + sneakers", "Clothing", qty: cap(((days + 1) / 2), 4), required: false,
      activityKind: "exercise")
  }
  if has("wedding", "formal_dinner") || dressCodes.contains("formal") {
    add(
      "Formal outfit (suit / dress)", "Clothing", notes: "Garment bag recommended",
      activityKind: "formal_dinner")
    add("Dress shoes", "Shoes", activityKind: "formal_dinner")
  }
  if has("business", "conference") || dressCodes.contains("business") {
    add("Business attire", "Clothing", qty: cap(((days + 1) / 2), 4), activityKind: "business")
  }
  if has("photography") {
    add(
      "Camera + memory cards", "Electronics", perTraveler: false, required: false,
      activityKind: "photography")
  }
  if has("concert", "nightlife") {
    add("Going-out outfit", "Clothing", required: false, activityKind: "nightlife")
  }

  /* ── Kids / group extras ── */
  if trip.trip_type == "family" {
    add(
      "Kids’ entertainment (tablet, books, games)", "Children's items", perTraveler: false,
      required: false, last_minute: true)
    add(
      "Kids’ snacks", "Children's items", perTraveler: false, required: false, status: "need",
      last_minute: true)
  }

  /* ── Always ── */
  add("First-aid kit", "Emergency supplies", perTraveler: false)
  add("Reusable water bottle", "Other", required: false)

  return items
}
