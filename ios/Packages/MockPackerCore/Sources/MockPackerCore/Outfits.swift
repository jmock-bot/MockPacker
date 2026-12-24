public struct ThemeFacts: Codable, Sendable {
  public let name: String
  public let colors: String?
  public let dress_code: String?
  public let required_accessories: String?
  public let date: String?
  public init(
    name: String, colors: String? = nil, dress_code: String? = nil,
    required_accessories: String? = nil, date: String? = nil
  ) {
    self.name = name
    self.colors = colors
    self.dress_code = dress_code
    self.required_accessories = required_accessories
    self.date = date
  }
}

public struct OutfitFacts: Codable, Sendable {
  public let top_item: String?
  public let bottom_item: String?
  public let shoes: String?
  public let date: String
  public let chosen: Bool
  public init(
    top_item: String? = nil, bottom_item: String? = nil, shoes: String? = nil, date: String,
    chosen: Bool
  ) {
    self.top_item = top_item
    self.bottom_item = bottom_item
    self.shoes = shoes
    self.date = date
    self.chosen = chosen
  }
}

public struct WearRecommendation: Codable, Sendable {
  public let headline: String
  public let pieces: [String]
  public let notes: [String]
}

public func recommendOutfit(
  weather: WeatherFacts?, activities: [ActivityFacts], theme: ThemeFacts?,
  otherOutfits: [OutfitFacts]
) -> WearRecommendation {
  var pieces = [String]()
  var notes = [String]()
  let dress = activities.compactMap { $0.dress_code?.lowercased() }
  let kinds = Set(activities.map(\.kind))
  var headline = "Casual and comfortable"
  if let theme {
    headline = "Theme day: \(theme.name)"
    if let colors = theme.colors, !colors.isEmpty { pieces.append("Palette: " + colors) }
    if let code = theme.dress_code, !code.isEmpty { pieces.append(code) }
    if let extra = theme.required_accessories, !extra.isEmpty {
      notes.append("Accessories: " + extra)
    }
  } else if dress.contains("formal") {
    headline = "Formal evening"
    pieces = ["Suit or formal dress", "Dress shoes", "Light layer for indoors"]
  } else if dress.contains("business") {
    headline = "Business ready"
    pieces = ["Business attire", "Comfortable dress shoes"]
  } else if !kinds.isDisjoint(with: ["beach", "pool"]) {
    headline = "Swim + sun day"
    pieces = ["Swimsuit + cover-up", "Sandals", "Hat + sunglasses"]
  } else if activities.contains(where: { $0.intensity == "high" }) {
    headline = "Built to move"
    pieces = ["Athletic wear", "Supportive sneakers"]
  } else {
    pieces = ["Comfortable top + bottoms", "Walking shoes"]
  }
  if let low = weather?.tMin, let high = weather?.tMax {
    notes.append("Forecast \(rounded(low))–\(rounded(high))°F")
    if low < 55 { pieces.append("Warm layer for the morning/evening") }
    if high >= 85 { notes.append("Hot afternoon — light, breathable fabrics") }
  }
  if weather?.precipProb ?? 0 >= 40 { pieces.append("Rain jacket or umbrella") }
  if weather?.windMax ?? 0 >= 20 { notes.append("Windy — skip loose hats and light skirts") }
  if activities.contains(where: { $0.setting != "indoor" }) {
    notes.append("Mostly outdoors — sunscreen before you head out")
  }
  var worn = [String]()
  for outfit in otherOutfits {
    for case let piece? in [outfit.top_item, outfit.bottom_item, outfit.shoes]
    where !piece.isEmpty && !worn.contains(piece) && worn.count < 3 { worn.append(piece) }
  }
  if !worn.isEmpty {
    notes.append("Already planned on other days: " + worn.joined(separator: ", "))
  }
  if !kinds.isDisjoint(with: ["sightseeing", "theme_park"]) {
    notes.append("Lots of walking — comfort over fashion for shoes")
  }
  return .init(headline: headline, pieces: pieces, notes: notes)
}
