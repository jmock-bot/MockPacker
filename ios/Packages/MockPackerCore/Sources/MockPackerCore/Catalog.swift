import Foundation

public struct ActivityKind: Sendable {
  public let id, label, icon: String
  public let defaultDress, defaultSetting, defaultIntensity: String?
}
public enum Catalog {
  public static let BAG_STATUSES = [
    "need", "considering", "own", "ordered", "shipped", "delivered",
  ]
  public static let BAG_STATUS_LABELS = [
    "need": "Need",
    "considering": "Considering",
    "own": "Own",
    "ordered": "Ordered",
    "shipped": "Shipped",
    "delivered": "Delivered",
  ]
  public static let DRESS_CODES = [
    "casual", "smart casual", "business", "formal", "athletic", "swim", "themed",
  ]
  public static let IN_HAND = ["own", "delivered"]
  public static let LODGING_TYPES = [
    "hotel", "resort", "cruise", "campground", "rental", "venue", "family/friends",
  ]
  public static let PACKING_CATEGORIES = [
    "Travel documents", "Clothing", "Shoes", "Outerwear", "Undergarments", "Toiletries", "Grooming",
    "Medication", "Electronics", "Chargers", "Work equipment", "Entertainment", "Food and snacks",
    "Children's items", "Outdoor equipment", "Sports equipment", "Emergency supplies",
    "Destination-specific", "Activity-specific", "Other",
  ]
  public static let ROLE_META = [
    "owner": (
      label: "Trip Owner",
      blurb: "Full control — edits everything, manages travelers, can delete the trip"
    ),
    "organizer": (
      label: "Organizer", blurb: "Edits itinerary, themes, and assignments; moderates comments"
    ),
    "traveler": (
      label: "Traveler", blurb: "Manages their own list, outfits, photos, comments, and votes"
    ),
    "viewer": (label: "Viewer", blurb: "Can view the trip but not make changes"),
  ]
  public static let SHIPMENT_STATUSES = [
    "order_placed", "preparing", "shipped", "in_transit", "out_for_delivery", "delivered",
    "delayed", "exception", "returned",
  ]
  public static let SHIPMENT_STATUS_LABELS = [
    "order_placed": "Order placed",
    "preparing": "Preparing",
    "shipped": "Shipped",
    "in_transit": "In transit",
    "out_for_delivery": "Out for delivery",
    "delivered": "Delivered",
    "delayed": "Delayed",
    "exception": "Exception",
    "returned": "Returned",
  ]
  public static let THEME_STATUS_LABELS = [
    "proposed": "Proposed",
    "voting": "Voting",
    "approved": "Approved",
  ]
  public static let TRANSPORTS = ["flight", "car", "train", "cruise", "bus", "other"]
  public static let TRIP_TYPES = ["personal", "family", "business", "romantic", "group", "event"]
  public static let activities: [ActivityKind] = [
    .init(
      id: "flight", label: "Flying", icon: "plane", defaultDress: nil, defaultSetting: "indoor",
      defaultIntensity: nil),
    .init(
      id: "road_trip", label: "Road trip", icon: "car", defaultDress: nil, defaultSetting: "mixed",
      defaultIntensity: nil),
    .init(
      id: "business", label: "Business meetings", icon: "briefcase", defaultDress: "business",
      defaultSetting: "indoor", defaultIntensity: nil),
    .init(
      id: "conference", label: "Conference", icon: "users", defaultDress: "business",
      defaultSetting: "indoor", defaultIntensity: nil),
    .init(
      id: "wedding", label: "Wedding", icon: "heart", defaultDress: "formal",
      defaultSetting: "mixed", defaultIntensity: nil),
    .init(
      id: "formal_dinner", label: "Formal dinner", icon: "glass", defaultDress: "formal",
      defaultSetting: "indoor", defaultIntensity: nil),
    .init(
      id: "casual_dinner", label: "Casual dinner", icon: "utensils", defaultDress: "smart casual",
      defaultSetting: "indoor", defaultIntensity: nil),
    .init(
      id: "nightlife", label: "Nightlife", icon: "moon", defaultDress: "smart casual",
      defaultSetting: "indoor", defaultIntensity: nil),
    .init(
      id: "beach", label: "Beach", icon: "sun", defaultDress: "swim", defaultSetting: "outdoor",
      defaultIntensity: "moderate"),
    .init(
      id: "pool", label: "Pool", icon: "waves", defaultDress: "swim", defaultSetting: "outdoor",
      defaultIntensity: nil),
    .init(
      id: "hiking", label: "Hiking", icon: "mountain", defaultDress: "athletic",
      defaultSetting: "outdoor", defaultIntensity: "high"),
    .init(
      id: "camping", label: "Camping", icon: "tent", defaultDress: nil, defaultSetting: "outdoor",
      defaultIntensity: "moderate"),
    .init(
      id: "golf", label: "Golf", icon: "flag", defaultDress: nil, defaultSetting: "outdoor",
      defaultIntensity: "moderate"),
    .init(
      id: "skiing", label: "Skiing / snow", icon: "snowflake", defaultDress: "athletic",
      defaultSetting: "outdoor", defaultIntensity: "high"),
    .init(
      id: "theme_park", label: "Theme park", icon: "party", defaultDress: nil,
      defaultSetting: "outdoor", defaultIntensity: "high"),
    .init(
      id: "cruise_day", label: "Cruise day", icon: "compass", defaultDress: nil,
      defaultSetting: "mixed", defaultIntensity: nil),
    .init(
      id: "worship", label: "Worship service", icon: "home", defaultDress: "smart casual",
      defaultSetting: "indoor", defaultIntensity: nil),
    .init(
      id: "family", label: "Family gathering", icon: "users", defaultDress: nil,
      defaultSetting: "mixed", defaultIntensity: nil),
    .init(
      id: "photography", label: "Photography", icon: "camera", defaultDress: "themed",
      defaultSetting: "outdoor", defaultIntensity: nil),
    .init(
      id: "exercise", label: "Exercise", icon: "fire", defaultDress: "athletic",
      defaultSetting: nil, defaultIntensity: "high"),
    .init(
      id: "sporting_event", label: "Sporting event", icon: "star", defaultDress: nil,
      defaultSetting: "outdoor", defaultIntensity: nil),
    .init(
      id: "concert", label: "Concert", icon: "music", defaultDress: nil, defaultSetting: "mixed",
      defaultIntensity: nil),
    .init(
      id: "shopping", label: "Shopping", icon: "cart", defaultDress: nil, defaultSetting: "indoor",
      defaultIntensity: nil),
    .init(
      id: "sightseeing", label: "Sightseeing", icon: "pin", defaultDress: nil,
      defaultSetting: "outdoor", defaultIntensity: "moderate"),
    .init(
      id: "outdoor", label: "Outdoor activities", icon: "wind", defaultDress: nil,
      defaultSetting: "outdoor", defaultIntensity: "moderate"),
    .init(
      id: "custom", label: "Custom activity", icon: "sparkle", defaultDress: nil,
      defaultSetting: nil, defaultIntensity: nil),
  ]
  public static func activityKind(_ id: String) -> ActivityKind {
    activities.first { $0.id == id } ?? activities[activities.count - 1]
  }
  public static func groupByCategory<T>(_ items: [T], category: KeyPath<T, String>) -> [(
    category: String, items: [T]
  )] {
    let groups = Dictionary(grouping: items, by: { $0[keyPath: category] })
    var seen = Set(PACKING_CATEGORIES)
    let order =
      PACKING_CATEGORIES + items.map { $0[keyPath: category] }.filter { seen.insert($0).inserted }
    return order.compactMap { key in groups[key].map { (key, $0) } }
  }
  public static let carriers = [
    "usps": "USPS", "ups": "UPS", "fedex": "FedEx", "dhl": "DHL", "amazon": "Amazon",
    "other": "Other / retailer",
  ]
  public static func carrierName(_ id: String?) -> String { carriers[id ?? ""] ?? id ?? "" }
  public static func trackingLink(_ carrier: String?, tracking: String?, override: String? = nil)
    -> URL?
  {
    if var raw = override?.trimmingCharacters(in: .whitespacesAndNewlines) {
      if raw.range(of: #"(?i)^[a-z0-9-]+(\.[a-z0-9-]+)+([/?#:]|$)"#, options: .regularExpression)
        != nil
      {
        raw = "https://" + raw
      }
      if let url = URL(string: raw), ["https", "http"].contains(url.scheme?.lowercased() ?? ""),
        let host = url.host, !host.isEmpty, url.user == nil, url.password == nil
      {
        return url
      }
    }
    let allowed = CharacterSet(
      charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()")
    guard let tracking, !tracking.isEmpty,
      let number = tracking.trimmingCharacters(in: .whitespacesAndNewlines).addingPercentEncoding(
        withAllowedCharacters: allowed)
    else { return nil }
    switch carrier {
    case "usps":
      return URL(string: "https://tools.usps.com/go/TrackConfirmAction?tLabels=" + number)
    case "ups": return URL(string: "https://www.ups.com/track?tracknum=" + number)
    case "fedex": return URL(string: "https://www.fedex.com/fedextrack/?trknbr=" + number)
    case "dhl":
      return URL(
        string:
          "https://www.dhl.com/us-en/home/tracking/tracking-express.html?submit=1&tracking-id="
          + number)
    case "amazon": return URL(string: "https://www.amazon.com/gp/css/order-history")
    default: return nil
    }
  }
}
