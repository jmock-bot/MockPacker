import Foundation

public struct ItemFacts: Codable, Sendable {
  public let id: String
  public let member_id: String?
  public let category: String
  public let required: Bool
  public let packed: Bool
  public let status: String
  public let activity_id: String?
  public init(
    id: String, member_id: String? = nil, category: String, required: Bool, packed: Bool,
    status: String, activity_id: String? = nil
  ) {
    self.id = id
    self.member_id = member_id
    self.category = category
    self.required = required
    self.packed = packed
    self.status = status
    self.activity_id = activity_id
  }
}

public struct ShipmentFacts: Codable, Sendable {
  public let status: String
  public let retailer: String?
  public let carrier: String
  public let eta_date: String?
  public let packing_item_id: String?
  public init(
    status: String, retailer: String? = nil, carrier: String, eta_date: String? = nil,
    packing_item_id: String? = nil
  ) {
    self.status = status
    self.retailer = retailer
    self.carrier = carrier
    self.eta_date = eta_date
    self.packing_item_id = packing_item_id
  }
}

public struct ReadinessAlert: Codable, Sendable {
  public let tone: String
  public let text: String
}

public struct Breakdown: Codable, Sendable {
  public let packing: Int
  public let shopping: Int
  public let shipping: Int
  public let documents: Int
  public let outfits: Int
  public let activityPrep: Int
}

public protocol TravelerFacts: Sendable {
  var id: String { get }
  var role: String { get }
}
public struct ProgressEntry<Member: TravelerFacts>: Sendable {
  public let member: Member
  public let packed, total, pct: Int
}
extension ProgressEntry: Encodable where Member: Encodable {}
public struct Readiness<Member: TravelerFacts>: Sendable {
  public let overall: Int
  public let breakdown: Breakdown
  public let alerts: [ReadinessAlert]
  public let perTraveler: [ProgressEntry<Member>]
}
extension Readiness: Encodable where Member: Encodable {}
public func computeReadiness<Member: TravelerFacts>(
  startDate: String, items: [ItemFacts], shipments: [ShipmentFacts], outfits: [OutfitFacts],
  themes: [ThemeFacts], activities: [ActivityFacts], members: [Member], today: String = todayIso()
) -> Readiness<Member> {
  func pct(_ done: Int, _ total: Int) -> Int {
    total == 0 ? 100 : rounded(Double(done) / Double(total) * 100)
  }
  func packedScore(_ list: [ItemFacts]) -> Int { pct(list.filter(\.packed).count, list.count) }
  let until = daysUntil(startDate, today: today) ?? 999
  let packing = packedScore(items.filter(\.required))
  let buy = items.filter { ["need", "considering"].contains($0.status) }.count
  let shopping = pct(items.count - buy, items.count)
  let shipping = pct(shipments.filter { $0.status == "delivered" }.count, shipments.count)
  let documents = packedScore(items.filter { $0.category == "Travel documents" })
  let formal = activities.filter { $0.dress_code == "formal" || $0.dress_code == "themed" }
  let dates = Set((themes.compactMap(\.date) + formal.compactMap(\.date)).filter { !$0.isEmpty })
  // Reference counts viewers in slots but omits them from traveler progress.
  let slots = dates.count * max(1, members.count)
  let chosen = outfits.filter { $0.chosen && dates.contains($0.date) }.count
  let outfitScore = pct(min(chosen, slots), slots)
  let linked = items.filter { $0.activity_id != nil }
  let prep = pct(
    linked.filter { $0.packed || ["own", "delivered"].contains($0.status) }.count, linked.count)
  var alerts = [ReadinessAlert]()
  func alert(_ tone: String, _ text: String) { alerts.append(.init(tone: tone, text: text)) }
  for s in shipments where s.status != "delivered" {
    let name = s.retailer ?? s.carrier.uppercased()
    let eta = s.eta_date ?? ""
    if ["delayed", "exception"].contains(s.status) {
      let detail = s.status == "delayed" ? "delayed" : "showing an exception"
      alert("rose", "Shipment from \(name) is " + detail + (eta.isEmpty ? "" : " — ETA " + eta))
    } else if !eta.isEmpty && eta >= startDate {
      alert("rose", "A \(name) shipment may not arrive before departure (ETA \(eta))")
    } else if !eta.isEmpty && (daysUntil(eta, today: today) ?? 0) >= until - 2 {
      alert("amber", "A \(name) delivery is cutting it close (ETA \(eta))")
    }
  }
  let tracked = Set(shipments.compactMap(\.packing_item_id))
  let missing = items.filter { $0.status == "ordered" && !tracked.contains($0.id) }.count
  if missing > 0 {
    alert("amber", "\(missing) ordered item\(missing > 1 ? "s have" : " has") no tracking added")
  }
  if buy > 0 && until <= 7 {
    alert(
      until <= 3 ? "rose" : "amber",
      "\(buy) item\(buy > 1 ? "s" : "") still need to be bought and departure is \(until) day\(until == 1 ? "" : "s") away"
    )
  }
  if documents < 100 && until <= 5 { alert("amber", "Travel documents are not all packed yet") }
  let progress = members.filter { $0.role != "viewer" }.map { member in
    let mine = items.filter { $0.member_id == member.id }
    return ProgressEntry(
      member: member, packed: mine.filter(\.packed).count, total: mine.count, pct: packedScore(mine)
    )
  }
  let first = Double(packing) * 0.35 + Double(shopping) * 0.2 + Double(shipping) * 0.15
  let score = first + Double(documents) * 0.1 + Double(outfitScore) * 0.1 + Double(prep) * 0.1
  return .init(
    overall: rounded(score),
    breakdown: .init(
      packing: packing, shopping: shopping, shipping: shipping, documents: documents,
      outfits: outfitScore, activityPrep: prep), alerts: alerts, perTraveler: progress)
}
