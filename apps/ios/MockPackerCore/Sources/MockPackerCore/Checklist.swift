public struct PackingCategory: Sendable, Identifiable {
    public let name: String
    public let items: [PackingItem]
    public var id: String { name }

    static let order = [
        "Travel documents", "Clothing", "Shoes", "Outerwear", "Undergarments", "Toiletries", "Grooming", "Medication",
        "Electronics", "Chargers", "Work equipment", "Entertainment", "Food and snacks", "Children's items",
        "Outdoor equipment", "Sports equipment", "Emergency supplies", "Destination-specific", "Activity-specific", "Other",
    ]

    /// Groups items by category in checklist order. Unknown categories go last,
    /// in the order they first appear.
    public static func group(_ items: [PackingItem]) -> [PackingCategory] {
        var names = order
        for item in items where !names.contains(item.category) { names.append(item.category) }
        let grouped = Dictionary(grouping: items, by: \.category)
        return names.compactMap { name in grouped[name].map { PackingCategory(name: name, items: $0) } }
    }
}
