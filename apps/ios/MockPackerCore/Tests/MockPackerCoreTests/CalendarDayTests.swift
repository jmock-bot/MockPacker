import Foundation
import Testing
@testable import MockPackerCore

struct CalendarDayTests {
    @Test(arguments: ["2027-08-14", "2028-02-29", "1999-12-31", "1970-01-01"])
    func readsAndWritesTheStoredForm(text: String) {
        #expect(CalendarDay(text)?.description == text)
    }

    @Test(arguments: ["", "2027-8-14", "2027-02-29", "2027-13-01", "2027-08-14T00:00:00Z", "abcd-ef-gh", "2027-08-1４"])
    func rejectsAnythingElse(text: String) {
        #expect(CalendarDay(text) == nil)
    }

    @Test func countsDaysAcrossDaylightSavingAndYears() throws {
        let day = try #require(CalendarDay("2027-03-13"))
        #expect(day.adding(days: 2).description == "2027-03-15")
        #expect(try day.days(until: #require(CalendarDay("2027-03-15"))) == 2)
        #expect(day.days(until: day) == 0)
        #expect(try #require(CalendarDay("2027-12-31")).adding(days: 1).description == "2028-01-01")
    }

    @Test func listsTripDays() throws {
        let start = try #require(CalendarDay("2027-08-30"))
        #expect(start.through(start.adding(days: 2)).map(\.description) == ["2027-08-30", "2027-08-31", "2027-09-01"])
        #expect(start.through(start) == [start])
        #expect(start.through(start.adding(days: -1)).isEmpty)
        #expect(start.through(start.adding(days: 400)).count == 60)
    }

    /// At 11:30 UTC three calendar dates are in use around the world.
    @Test(arguments: [("Pacific/Kiritimati", "2027-08-15"), ("Asia/Tokyo", "2027-08-14"), ("UTC", "2027-08-14"), ("America/Chicago", "2027-08-14"), ("Pacific/Pago_Pago", "2027-08-14"), ("Etc/GMT+12", "2027-08-13")])
    func todayFollowsTheTimeZone(zone: String, expected: String) throws {
        let now = try Date("2027-08-14T11:30:00Z", strategy: .iso8601)
        #expect(try CalendarDay.today(at: now, in: #require(TimeZone(identifier: zone))).description == expected)
    }

    @Test func displaysTheSameDayEverywhere() {
        let style = Date.FormatStyle(locale: Locale(identifier: "en_US")).weekday(.wide).month(.abbreviated).day()
        #expect(CalendarDay("2027-08-14")?.formatted(style) == "Saturday, Aug 14")
    }

    @Test func categoriesFollowChecklistOrder() {
        let items = ["Surf gear", "Other", "Shoes", "Travel documents", "Shoes"].enumerated().map {
            PackingItem(id: "\($0.offset)", memberId: nil, name: "", category: $0.element, packed: false)
        }
        #expect(PackingCategory.group(items).map(\.name) == ["Travel documents", "Shoes", "Other", "Surf gear"])
        #expect(PackingCategory.group(items)[1].items.map(\.id) == ["2", "4"])
    }
}
