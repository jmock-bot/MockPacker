import Foundation
import Testing
@testable import MockPackerCore

/// Checks the Swift rules against the results recorded from the web app, in
/// packages/core/test/golden. If one fails, the two apps would disagree.
struct GoldenTests {
    struct Inputs: Decodable {
        struct Packing: Decodable { let trip: TripFacts; let activities: [PlannedActivity]; let weather: [WeatherDay] }
        struct Wear: Decodable { let weather: WeatherDay?; let activities: [Activity]; let theme: Theme?; let otherOutfits: [Outfit] }
        struct Ready: Decodable {
            let today: CalendarDay, trip: Trip, items: [PackingItem], shipments: [Shipment], outfits: [Outfit]
            let themes: [Theme], activities: [Activity], members: [TripMember]
        }
        let packing: [String: Packing]
        let outfits: [String: Wear]
        let readiness: [String: Ready]
    }

    struct ExpectedReadiness: Decodable {
        struct Traveler: Decodable { let member: TripMember; let packed: Int; let total: Int; let pct: Int }
        let overall: Int, breakdown: Readiness.Parts, alerts: [Readiness.Alert], perTraveler: [Traveler]
    }

    static func load<T: Decodable>(_ name: String, as type: T.Type = T.self) throws -> T {
        var root = URL(filePath: #filePath)
        for _ in 0..<6 { root.deleteLastPathComponent() }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(T.self, from: Data(contentsOf: root.appending(path: "packages/core/test/golden/\(name).json")))
    }

    @Test func packingLists() throws {
        let inputs = try Self.load("inputs", as: Inputs.self).packing
        let expected = try Self.load("packing", as: [String: [GeneratedItem]].self)
        #expect(!expected.isEmpty && Set(inputs.keys) == Set(expected.keys))
        for (name, i) in inputs {
            #expect(generatePackingList(trip: i.trip, activities: i.activities, weather: i.weather) == expected[name], "\(name)")
        }
    }

    @Test func outfitAdvice() throws {
        let inputs = try Self.load("inputs", as: Inputs.self).outfits
        let expected = try Self.load("outfits", as: [String: OutfitAdvice].self)
        #expect(!expected.isEmpty && Set(inputs.keys) == Set(expected.keys))
        for (name, i) in inputs {
            let advice = recommendOutfit(weather: i.weather, activities: i.activities, theme: i.theme, otherOutfits: i.otherOutfits)
            #expect(advice == expected[name], "\(name)")
        }
    }

    @Test func readiness() throws {
        let inputs = try Self.load("inputs", as: Inputs.self).readiness
        let expected = try Self.load("readiness", as: [String: ExpectedReadiness].self)
        #expect(!expected.isEmpty && Set(inputs.keys) == Set(expected.keys))
        for (name, i) in inputs {
            let want = try #require(expected[name])
            let got = Readiness(
                today: i.today, trip: i.trip, items: i.items, shipments: i.shipments, outfits: i.outfits,
                themes: i.themes, activities: i.activities, members: i.members
            )
            #expect(got.overall == want.overall, "\(name)")
            #expect(got.parts == want.breakdown, "\(name)")
            #expect(got.alerts == want.alerts, "\(name)")
            #expect(got.travelers.map { [$0.member.id, "\($0.packed)", "\($0.total)", "\($0.percent)"] }
                == want.perTraveler.map { [$0.member.id, "\($0.packed)", "\($0.total)", "\($0.pct)"] }, "\(name)")
        }
    }
}
