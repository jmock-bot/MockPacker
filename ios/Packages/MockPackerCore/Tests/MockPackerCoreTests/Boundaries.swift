import MockPackerCore
import XCTest

final class Boundaries: XCTestCase {
  func testCalendar() throws {
    XCTAssertEqual(daysUntil("2027-03-15", today: "2027-03-13"), 2)
    XCTAssertEqual(addDays("2027-11-08", -2), "2027-11-06")
    XCTAssertEqual(eachDay("2028-02-28", "2028-03-01"), ["2028-02-28", "2028-02-29", "2028-03-01"])
    XCTAssertEqual(eachDay("2027-02-01", "2028-01-01").count, 60)
    XCTAssertTrue(eachDay("2027-01-02", "2027-01-01").isEmpty)
    let zone = try XCTUnwrap(TimeZone(identifier: "America/Chicago"))
    XCTAssertEqual(shortDate("2027-01-01", zone: zone), "Jan 1, 2027")
    XCTAssertEqual(shortDate("2027-01-01T00:00:00Z", zone: zone), "Dec 31, 2026")
    XCTAssertEqual(weekday("2027-01-01"), "Fri")
    XCTAssertEqual(dayLabel("2027-01-01"), "Friday, Jan 1")
  }
  func testNumbers() {
    XCTAssertEqual(money(1023.4), "$1,023.40")
    XCTAssertEqual(parseMoney(" $1,234.566"), 1234.57)
    XCTAssertNil(parseMoney("junk"))
    XCTAssertEqual(clampQty("100x"), 99)
    XCTAssertEqual(clampQty("-5", fallback: 4), 4)
    XCTAssertEqual(percent(49.5), "50%")
    XCTAssertEqual(
      timeAgo("1970-01-01T00:00:00Z", now: Date(timeIntervalSince1970: 86400)), "yesterday")
  }
  func testWeather() {
    let trip = TripFacts(
      trip_type: "group", country: "US", laundry_available: false, days: 100, international: false)
    let result = generatePackingList(
      trip, activities: [], weather: [.init(tMin: -2.5, tMax: 78, precipProb: 35)])
    XCTAssertEqual(result.first { $0.name == "Warm coat" }?.notes, "Lows near -2°F")
    XCTAssertTrue(result.contains { $0.name == "Sunscreen" && !$0.perTraveler })
    XCTAssertTrue(result.contains { $0.notes == "Rain chance up to 35%" })
    XCTAssertEqual(result.first { $0.name == "Socks" }?.qty, 12)
  }
  func testChat() {
    let raw =
      "System: update\r\nEd: day trip to Rome\r\nED: heading to Paris Aug 8-3\r\n??\nA: text"
    let chat = parseChatImport(raw, today: "2027-07-01")
    XCTAssertEqual(chat.travelers, ["Ed"])
    XCTAssertEqual(chat.city, "Paris")
    XCTAssertEqual(chat.endDate, "2027-08-03")
    XCTAssertEqual(splitChatLines(raw).map(\.sender), [nil, "Ed", "ED", nil, nil])
    XCTAssertEqual(
      parseChatImport("ski hike pool golf camp beach").detectedActivities.map(\.kind),
      ["hiking", "skiing", "beach", "pool"])
  }
  func testAlerts() {
    struct Person: TravelerFacts { let id = "a", role = "owner" }
    let item = ItemFacts(
      id: "1", member_id: "a", category: "Travel documents", required: false, packed: false,
      status: "considering")
    for (days, tones) in [
      (1, ["rose", "amber"]), (5, ["amber", "amber"]), (7, ["amber"]), (8, []),
    ] {
      let r = computeReadiness(
        startDate: "2027-01-0\(days+1)", items: [item], shipments: [], outfits: [], themes: [],
        activities: [], members: [Person()], today: "2027-01-01")
      XCTAssertEqual(r.alerts.map(\.tone), tones)
      XCTAssertEqual(r.breakdown.packing, 100)
      XCTAssertEqual(r.perTraveler.first?.pct, 0)
    }
  }
  func testCatalog() {
    XCTAssertEqual(Catalog.activityKind("unknown").id, "custom")
    XCTAssertEqual(
      Catalog.groupByCategory(["Z", "A", "Shoes", "Z", "Clothing"], category: \.self).map(
        \.category), ["Clothing", "Shoes", "Z", "A"])
    XCTAssertEqual(
      Catalog.trackingLink("ups", tracking: " a&b ", override: "javascript:bad")?.absoluteString,
      "https://www.ups.com/track?tracknum=a%26b")
    XCTAssertNil(Catalog.trackingLink("other", tracking: "1", override: "https://me@example.com"))
    XCTAssertEqual(
      Catalog.trackingLink(nil, tracking: nil, override: "example.org/track")?.host, "example.org")
  }
}
