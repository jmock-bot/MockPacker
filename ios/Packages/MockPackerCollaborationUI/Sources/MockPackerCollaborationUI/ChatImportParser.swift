import Foundation

/// Deterministic heuristic parser for "create a trip from a group chat",
/// mirroring packages/core/src/chatImport.ts rule for rule so the iOS
/// preview guesses the same things the web preview guesses. No external
/// API; results are editable fields, not facts.
///
/// Provisional home: when MockPackerCore (#15) ports chatImport.ts, the
/// app injects that parser through ChatImportParsing and this file goes
/// away. Until then the golden example below is covered by tests here.
public struct HeuristicChatImportParser: ChatImportParsing {
    public init() {}

    public static let exampleChatText = """
        Maya: ok so are we doing Lisbon Aug 14–20??
        Jon: yes!! I already found a flight
        Priya: I want to do the day trip to Sintra
        Maya: + we need snorkel gear for the coast day
        """

    /// import_trip_chat accepts this many lines; longer chats keep the newest.
    public static let maxImportLines = 2000

    public func parse(_ raw: String, today: Date) -> ParsedChatImport {
        let lines = Self.nonEmptyLines(raw)
        let text = lines.joined(separator: " ")
        let dates = Self.extractDates(text, today: today)
        let city = Self.extractCity(text)
        return ParsedChatImport(
            suggestedName: city.isEmpty ? "Imported Trip" : "\(city) Getaway",
            city: city,
            startDate: dates.start,
            endDate: dates.end,
            travelers: Self.extractTravelers(lines),
            detectedActivities: Self.extractActivities(text)
        )
    }

    public func splitLines(_ raw: String) -> [ImportedChatLine] {
        Self.nonEmptyLines(raw).map { line in
            if let sender = Self.sender(of: line) {
                return ImportedChatLine(authorName: sender.name, body: sender.body)
            }
            return ImportedChatLine(authorName: "Imported", body: line)
        }
    }

    // MARK: - Pieces

    static func nonEmptyLines(_ raw: String) -> [String] {
        raw.split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    private static let months = [
        "jan", "feb", "mar", "apr", "may", "jun",
        "jul", "aug", "sep", "oct", "nov", "dec",
    ]

    private static func regex(_ pattern: String, _ options: NSRegularExpression.Options = []) -> NSRegularExpression {
        // Patterns are compile-time constants; a failure here is a bug
        // the parser tests exist to catch.
        try! NSRegularExpression(pattern: pattern, options: options)
    }

    private static func firstMatch(
        _ pattern: String, in text: String, options: NSRegularExpression.Options = []
    ) -> NSTextCheckingResult? {
        regex(pattern, options).firstMatch(
            in: text, range: NSRange(text.startIndex..., in: text))
    }

    private static func group(_ match: NSTextCheckingResult, _ index: Int, in text: String) -> String? {
        guard index < match.numberOfRanges,
              let range = Range(match.range(at: index), in: text)
        else { return nil }
        return String(text[range])
    }

    /// Nearest occurrence of month/day that isn't in the past (trips are upcoming).
    private static func resolveYear(monthIndex: Int, day: Int, today: Date) -> Int {
        let calendar = Calendar.current
        let year = calendar.component(.year, from: today)
        let candidate = date(year: year, monthIndex: monthIndex, day: day)
        return candidate < calendar.startOfDay(for: today) ? year + 1 : year
    }

    private static func date(year: Int, monthIndex: Int, day: Int) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = monthIndex + 1
        components.day = day
        components.hour = 12
        return Calendar.current.date(from: components) ?? Date(timeIntervalSince1970: 0)
    }

    private static func extractDates(_ text: String, today: Date) -> (start: Date?, end: Date?) {
        let month = "(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\\.?";
        let pattern = "\\b\(month)\\s+(\\d{1,2})(?:\\s*(?:st|nd|rd|th)?\\s*(?:–|—|-|to|through)\\s*(?:\(month)\\s+)?(\\d{1,2}))?"
        guard let match = firstMatch(pattern, in: text, options: [.caseInsensitive]),
              let startMonthText = group(match, 1, in: text),
              let startDayText = group(match, 2, in: text),
              let startMonth = months.firstIndex(of: startMonthText.lowercased()),
              let startDay = Int(startDayText), startDay > 0
        else { return (nil, nil) }

        let endMonth = group(match, 3, in: text)
            .flatMap { months.firstIndex(of: $0.lowercased()) } ?? startMonth
        let endDay = group(match, 4, in: text).flatMap(Int.init) ?? startDay
        let startYear = resolveYear(monthIndex: startMonth, day: startDay, today: today)
        let endYear = endMonth < startMonth ? startYear + 1 : startYear
        return (
            date(year: startYear, monthIndex: startMonth, day: startDay),
            date(year: endYear, monthIndex: endMonth, day: endDay)
        )
    }

    /// "day trip to" is deliberately excluded — that phrase feeds the
    /// activity rules instead (e.g. "Sintra day trip"), not the destination.
    private static func extractCity(_ text: String) -> String {
        let triggers = ["heading to", "going to", "trip to", "flying to", "doing", "in"]
        for trigger in triggers {
            let pattern = "(?<!day )\\b\(trigger)\\s+([A-Z][a-zA-Z']+(?:\\s[A-Z][a-zA-Z']+){0,2})"
            let expression = regex(pattern)
            let range = NSRange(text.startIndex..., in: text)
            for match in expression.matches(in: text, range: range) {
                guard let captured = group(match, 1, in: text) else { continue }
                let candidate = trimTrailingMonth(captured.trimmingCharacters(in: .whitespaces))
                let lower = candidate.lowercased()
                if months.contains(where: { lower.hasPrefix($0) }) { continue }
                if ["I", "We", "You", "The"].contains(candidate) { continue }
                return candidate
            }
        }
        return ""
    }

    /// Multi-word captures can run into a trailing date ("Lisbon Aug") — drop it.
    private static func trimTrailingMonth(_ candidate: String) -> String {
        var words = candidate.split(separator: " ").map(String.init)
        while words.count > 1,
              let last = words.last,
              months.contains(where: { last.lowercased().hasPrefix($0) }) {
            words.removeLast()
        }
        return words.joined(separator: " ")
    }

    private static let nonNameSenders: Set<String> = ["ok", "yes", "no", "note", "system", "update"]

    private static func sender(of line: String) -> (name: String, body: String)? {
        guard let match = firstMatch("^([A-Z][A-Za-z'.-]{1,20}):\\s*(.+)$", in: line),
              let name = group(match, 1, in: line),
              let body = group(match, 2, in: line),
              !nonNameSenders.contains(name.lowercased())
        else { return nil }
        return (name.trimmingCharacters(in: .whitespaces), body.trimmingCharacters(in: .whitespaces))
    }

    private static func extractTravelers(_ lines: [String]) -> [String] {
        var seen: [String] = []
        for line in lines {
            guard let sender = sender(of: line) else { continue }
            if !seen.contains(where: { $0.lowercased() == sender.name.lowercased() }) {
                seen.append(sender.name)
            }
            if seen.count >= 10 { break }
        }
        return seen
    }

    private struct ActivityRule: Sendable {
        var pattern: String
        var kind: String
        var label: @Sendable (String?) -> String
    }

    private static let activityRules: [ActivityRule] = [
        ActivityRule(pattern: "day trip to ([A-Z][a-zA-Z']+)", kind: "sightseeing",
                     label: { "\($0 ?? "") day trip" }),
        ActivityRule(pattern: "\\bsnorkel", kind: "beach", label: { _ in "Snorkeling" }),
        ActivityRule(pattern: "\\bdiving\\b|\\bscuba\\b", kind: "beach", label: { _ in "Diving" }),
        ActivityRule(pattern: "\\bhik(e|ing)\\b", kind: "hiking", label: { _ in "Hiking" }),
        ActivityRule(pattern: "\\bski(ing)?\\b", kind: "skiing", label: { _ in "Skiing" }),
        ActivityRule(pattern: "\\bbeach\\b", kind: "beach", label: { _ in "Beach day" }),
        ActivityRule(pattern: "\\bpool\\b", kind: "pool", label: { _ in "Pool" }),
        ActivityRule(pattern: "\\bgolf", kind: "golf", label: { _ in "Golf" }),
        ActivityRule(pattern: "\\bcamp(ing)?\\b", kind: "camping", label: { _ in "Camping" }),
        ActivityRule(pattern: "\\bwedding\\b", kind: "wedding", label: { _ in "Wedding" }),
        ActivityRule(pattern: "\\bformal dinner\\b|\\bfancy dinner\\b", kind: "formal_dinner",
                     label: { _ in "Formal dinner" }),
        ActivityRule(pattern: "\\bconcert\\b", kind: "concert", label: { _ in "Concert" }),
        ActivityRule(pattern: "\\bmuseum\\b|\\bsightsee", kind: "sightseeing", label: { _ in "Sightseeing" }),
        ActivityRule(pattern: "\\bshopping\\b", kind: "shopping", label: { _ in "Shopping" }),
        ActivityRule(pattern: "\\btheme park\\b", kind: "theme_park", label: { _ in "Theme park" }),
        ActivityRule(pattern: "\\bkayak", kind: "outdoor", label: { _ in "Kayaking" }),
    ]

    private static func extractActivities(_ text: String) -> [ActivityDraft] {
        var out: [ActivityDraft] = []
        for rule in activityRules {
            guard let match = firstMatch(rule.pattern, in: text, options: [.caseInsensitive])
            else { continue }
            let label = rule.label(group(match, 1, in: text))
            if !out.contains(where: { $0.label == label }) {
                out.append(ActivityDraft(label: label, kind: rule.kind))
            }
            if out.count >= 4 { break }
        }
        return out
    }
}
