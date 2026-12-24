import MockPackerCore

struct TripData {
    var trip: Trip
    var members: [TripMember]
    var items: [PackingItem]
    var activities: [Activity]
    var outfits: [Outfit]
    var themes: [Theme]
    var shipments: [Shipment]
    var weather: [WeatherDay]
}

extension TripData {
    /// Follows the web app's demo trip (supabase/migrations/002_demo.sql), leaving 12 days after `today`.
    static func sample(today: CalendarDay) -> TripData {
        let start = today.adding(days: 12)
        func day(_ n: Int) -> CalendarDay { start.adding(days: n) }

        func item(
            _ owner: String?, _ name: String, _ category: String, packed: Bool, qty: Int = 1, required: Bool = true,
            status: BagStatus = .own, day: CalendarDay? = nil, activity: String? = nil, lastMinute: Bool = false, notes: String? = nil
        ) -> PackingItem {
            PackingItem(
                id: "\(owner ?? "shared"):\(name)", memberId: owner, name: name, category: category, qty: qty, required: required,
                packed: packed, status: status, day: day, activityId: activity, lastMinute: lastMinute, notes: notes
            )
        }
        func activity(
            _ id: String, _ name: String, kind: String, day date: Int, at time: String, _ location: String,
            dress: String, setting: String, intensity: String
        ) -> Activity {
            Activity(
                id: id, name: name, kind: kind, date: day(date), startTime: time, location: location,
                dressCode: dress, setting: setting, intensity: intensity
            )
        }
        func weather(_ n: Int, low: Double, high: Double, rain: Double) -> WeatherDay {
            WeatherDay(date: day(n), tMax: high, tMin: low, precipProb: rain, windMax: 9)
        }

        return TripData(
            trip: Trip(id: "sample-trip", name: "Cousins’ Beach Week", city: "Hilton Head Island", startDate: start, endDate: day(4)),
            members: [
                TripMember(id: "you", name: "You", role: .owner),
                TripMember(id: "maya", name: "Maya", role: .organizer),
                TripMember(id: "jordan", name: "Jordan", role: .traveler),
                TripMember(id: "nia", name: "Nia", role: .traveler),
            ],
            items: [
                item("you", "Driver’s license", "Travel documents", packed: true, day: day(0), lastMinute: true),
                item("you", "Beach house confirmation", "Travel documents", packed: true, day: day(0), notes: "Saved offline in email"),
                item("you", "T-shirts", "Clothing", packed: true, qty: 5),
                item("you", "Shorts", "Clothing", packed: true, qty: 3),
                item("you", "Swimsuit", "Clothing", packed: true, qty: 2, day: day(1), activity: "beach"),
                item("you", "White linen outfit", "Clothing", packed: false, day: day(4), activity: "photos", notes: "Theme day"),
                item("you", "Toiletry kit", "Toiletries", packed: false, lastMinute: true),
                item("you", "Phone charger", "Electronics", packed: false, lastMinute: true),
                item("maya", "Sundresses", "Clothing", packed: true, qty: 3),
                item("maya", "Swimsuit + cover-up", "Clothing", packed: true, qty: 2, day: day(1), activity: "beach"),
                item("maya", "Formal dress", "Clothing", packed: true, day: day(3), activity: "dinner", notes: "For The Ocean Room"),
                item("maya", "Sunscreen SPF 50", "Toiletries", packed: false, qty: 2, status: .need, day: day(1), notes: "Reef-safe"),
                item("jordan", "Polo shirts", "Clothing", packed: false, qty: 3),
                item("jordan", "Navy blazer", "Clothing", packed: false, day: day(3), activity: "dinner", notes: "Required for dinner"),
                item("jordan", "Water shoes", "Shoes", packed: false, status: .need, day: day(2), activity: "kayak", notes: "For kayak tour"),
                item("nia", "White maxi dress", "Clothing", packed: false, status: .ordered, day: day(4), activity: "photos", notes: "Theme day photos"),
                item("nia", "Sandals", "Shoes", packed: true, status: .delivered),
                item(nil, "First-aid kit", "Emergency supplies", packed: false, notes: "Anyone can pack it"),
                item(nil, "Beach umbrella + chairs", "Outdoor equipment", packed: false, required: false, day: day(1), notes: "Fits in the cargo box"),
                item(nil, "Car snacks + cooler", "Food and snacks", packed: false, status: .need, day: day(0), lastMinute: true),
            ],
            activities: [
                activity("drive", "Drive down + check-in", kind: "road_trip", day: 0, at: "09:00", "I-16 to Hilton Head", dress: "casual", setting: "mixed", intensity: "low"),
                activity("beach", "Beach + pool day", kind: "beach", day: 1, at: "10:00", "Coligny Beach", dress: "swim", setting: "outdoor", intensity: "moderate"),
                activity("kayak", "Kayak eco tour", kind: "outdoor", day: 2, at: "08:30", "Broad Creek Marina", dress: "athletic", setting: "outdoor", intensity: "high"),
                activity("dinner", "Formal dinner", kind: "formal_dinner", day: 3, at: "19:00", "The Ocean Room", dress: "formal", setting: "indoor", intensity: "low"),
                activity("photos", "Family beach photos", kind: "photography", day: 4, at: "18:00", "Folly Field Beach", dress: "themed", setting: "outdoor", intensity: "low"),
            ],
            outfits: [
                Outfit(id: "o1", memberId: "you", date: day(4), title: "All-white linen", topItem: "White linen shirt", bottomItem: "Cream chinos", shoes: "Tan sandals", chosen: true),
                Outfit(id: "o2", memberId: "maya", date: day(3), title: "Ocean Room formal", topItem: "Emerald midi dress", bottomItem: nil, shoes: "Nude heels", chosen: true),
                Outfit(id: "o3", memberId: "jordan", date: day(3), title: "Dinner classic", topItem: "White dress shirt + navy blazer", bottomItem: "Gray slacks", shoes: "Brown loafers", chosen: true),
            ],
            themes: [
                Theme(id: "all-white", name: "All-White Beach Photos", date: day(4), colors: "white, cream, tan", dressCode: "All-white resort wear", requiredAccessories: "Barefoot or tan sandals, no logos"),
            ],
            shipments: [
                Shipment(id: "sandals", packingItemId: "nia:Sandals", carrier: "ups", retailer: "DSW", status: .delivered, etaDate: today.adding(days: -1)),
                Shipment(id: "dress", packingItemId: "nia:White maxi dress", carrier: "fedex", retailer: "Nordstrom", status: .delayed, etaDate: day(-1)),
            ],
            weather: [
                weather(0, low: 71, high: 84, rain: 10), weather(1, low: 73, high: 88, rain: 15), weather(2, low: 72, high: 85, rain: 45),
                weather(3, low: 70, high: 83, rain: 20), weather(4, low: 71, high: 86, rain: 5),
            ]
        )
    }
}
