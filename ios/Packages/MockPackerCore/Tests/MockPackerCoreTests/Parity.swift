import Foundation
import MockPackerCore
import XCTest

private struct Packing: Decodable {
  let trip: TripFacts
  let activities: [ActivityFacts]
  let weather: [WeatherFacts]
}
private struct Outfit: Decodable {
  let activities: [ActivityFacts]
  let weather: WeatherFacts?
  let theme: ThemeFacts?
  let otherOutfits: [OutfitFacts]
}
private struct Member: TravelerFacts, Decodable {
  let id, role: String
}
private struct Trip: Decodable { let start_date: String }
private struct Ready: Decodable {
  let trip: Trip
  let activities: [ActivityFacts]
  let items: [ItemFacts]
  let shipments: [ShipmentFacts]
  let outfits: [OutfitFacts]
  let themes: [ThemeFacts]
  let members: [Member]
}
private struct Inputs: Decodable {
  let packing: [String: Packing], outfits: [String: Outfit], readiness: [String: Ready],
    chatImport: [String: String]
  let readinessToday, chatToday: String
}
private func json(_ value: some Encodable) throws -> Any {
  try JSONSerialization.jsonObject(with: JSONEncoder().encode(value))
}
final class Parity: XCTestCase {
  private let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()
  func testGolden() throws {
    let bytes = try Data(contentsOf: root.appendingPathComponent("inputs.json"))
    let inputs = try JSONDecoder().decode(Inputs.self, from: bytes)
    let raw = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? NSDictionary)
    func compare<T>(_ file: String, _ cases: [String: T], run: (String, T) throws -> Any) throws {
      let url = root.appendingPathComponent("../../../packages/core/test/golden/" + file + ".json")
        .standardizedFileURL
      let expected = try XCTUnwrap(
        JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: NSObject])
      XCTAssertEqual(Set(expected.keys), Set(cases.keys))
      for (key, input) in cases {
        let actual = try run(key, input)
        XCTAssertEqual(actual as? NSObject, expected[key], file + "." + key)
      }
    }
    try compare("packing", inputs.packing) { _, v in
      try json(generatePackingList(v.trip, activities: v.activities, weather: v.weather))
    }
    try compare("outfits", inputs.outfits) { _, v in
      try json(
        recommendOutfit(
          weather: v.weather, activities: v.activities, theme: v.theme, otherOutfits: v.otherOutfits
        ))
    }
    try compare("readiness", inputs.readiness) { key, v in
      let r = computeReadiness(
        startDate: v.trip.start_date, items: v.items, shipments: v.shipments, outfits: v.outfits,
        themes: v.themes, activities: v.activities, members: v.members, today: inputs.readinessToday
      )
      // Restore unused fixture columns, including explicit nulls, by returned member ID.
      let scenario = (raw["readiness"] as? NSDictionary)?[key] as? NSDictionary
      let members = try XCTUnwrap(scenario?["members"] as? [NSDictionary])
      let progress = try r.perTraveler.map { entry -> [String: Any] in
        let member = try XCTUnwrap(members.first { ($0["id"] as? String) == entry.member.id })
        return ["member": member, "packed": entry.packed, "total": entry.total, "pct": entry.pct]
      }
      return [
        "overall": r.overall, "breakdown": try json(r.breakdown), "alerts": try json(r.alerts),
        "perTraveler": progress,
      ] as [String: Any]
    }
    try compare("chatImport", inputs.chatImport) { _, v in
      let r = parseChatImport(v, today: inputs.chatToday)
      let parsed: [String: Any] = [
        "suggestedName": r.suggestedName, "city": r.city, "startDate": r.startDate as Any,
        "endDate": r.endDate as Any, "travelers": r.travelers,
        "detectedActivities": try json(r.detectedActivities),
      ]
      let lines = splitChatLines(v).map { ["sender": $0.sender as Any, "body": $0.body] }
      return ["parsed": parsed, "lines": lines] as [String: Any]
    }
  }
}
