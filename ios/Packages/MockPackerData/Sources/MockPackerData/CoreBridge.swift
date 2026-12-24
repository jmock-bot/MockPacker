import Foundation
import MockPackerContracts
import MockPackerCore

// Keep Core portable and its golden representations unchanged.
extension Trip {
  public func facts(days: Int, international: Bool) -> TripFacts {
    .init(
      trip_type: tripType.rawValue, transport: transport, lodging_type: lodgingType,
      country: country, laundry_available: laundryAvailable, days: days,
      international: international)
  }
}
extension Activity {
  public var facts: ActivityFacts {
    .init(
      kind: kind, dress_code: dressCode, intensity: intensity, setting: setting,
      date: date?.rawValue)
  }
}
extension WeatherDay {
  public var facts: WeatherFacts {
    .init(tMin: tMin, tMax: tMax, precipProb: precipProb, windMax: windMax)
  }
}
extension PackingItem {
  public var facts: ItemFacts {
    .init(
      id: id.uuidString, member_id: memberID?.uuidString, category: category, required: required,
      packed: packed, status: status.rawValue, activity_id: activityID?.uuidString)
  }
}
extension Theme {
  public var facts: ThemeFacts {
    .init(
      name: name, colors: colors, dress_code: dressCode, required_accessories: requiredAccessories,
      date: date?.rawValue)
  }
}
extension Outfit {
  public var facts: OutfitFacts {
    .init(
      top_item: topItem, bottom_item: bottomItem, shoes: shoes, date: date.rawValue, chosen: chosen)
  }
}
extension Shipment {
  public var facts: ShipmentFacts {
    .init(
      status: status.rawValue, retailer: retailer, carrier: carrier, eta_date: etaDate?.rawValue,
      packing_item_id: packingItemID?.uuidString)
  }
}
public struct MemberFacts: TravelerFacts {
  public let member: TripMember
  public init(_ member: TripMember) { self.member = member }
  public var id: String { member.id.uuidString }
  public var role: String { member.role.rawValue }
}
extension ParsedChatLine {
  public var imported: ImportedLine { .init(sender: sender, body: body) }
}
extension GeneratedItem {
  public func draft(memberID: UUID?, activityID: UUID?) throws -> PackingItemDraft {
    guard let bag = BagStatus(rawValue: status) else { throw RepositoryError.invalidInput }
    return .init(
      name: name, category: category, qty: qty, required: required, status: bag, memberID: memberID,
      activityID: activityID, lastMinute: last_minute, notes: notes)
  }
}
