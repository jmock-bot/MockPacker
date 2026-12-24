import Foundation

/// A calendar date with no time or time zone, such as a trip's start date.
///
/// Trip dates are stored as `YYYY-MM-DD`. Turning them into a `Date` too early is
/// what makes a day shift in some time zones, so all day arithmetic happens here.
public struct CalendarDay: Hashable, Comparable, Codable, Sendable, CustomStringConvertible, Identifiable {
    /// Days since January 1, 1970.
    private let number: Int

    private init(number: Int) { self.number = number }

    /// The current day for someone in `timeZone`.
    public static func today(at now: Date = .now, in timeZone: TimeZone = .current) -> CalendarDay {
        let local = now.timeIntervalSince1970 + Double(timeZone.secondsFromGMT(for: now))
        return CalendarDay(number: Int((local / 86_400).rounded(.down)))
    }

    /// Reads `YYYY-MM-DD`. Returns nil for anything else, including dates that don't exist.
    public init?(_ text: String) {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.map(\.count) == [4, 2, 2], text.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == "-") }),
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
              let date = Self.utc.date(from: DateComponents(year: year, month: month, day: day))
        else { return nil }
        self.init(number: Int((date.timeIntervalSince1970 / 86_400).rounded(.down)))
        guard description == text else { return nil }
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)
        guard let day = CalendarDay(text) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Expected YYYY-MM-DD, got \(text)")
        }
        self = day
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(description)
    }

    public var id: Int { number }

    /// `YYYY-MM-DD`, the stored form.
    public var description: String {
        let c = Self.utc.dateComponents([.year, .month, .day], from: utcMidnight)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    public static func < (a: CalendarDay, b: CalendarDay) -> Bool { a.number < b.number }

    public func adding(days: Int) -> CalendarDay { CalendarDay(number: number + days) }

    /// Calendar days from this day to `other`: 0 for the same day, 1 for the next.
    public func days(until other: CalendarDay) -> Int { other.number - number }

    /// Every day from this one through `last`, capped at 60 like the web app.
    public func through(_ last: CalendarDay) -> [CalendarDay] {
        guard self <= last else { return [] }
        return (number...min(last.number, number + 59)).map(CalendarDay.init(number:))
    }

    /// For display, always formatted in UTC so that it names this same day everywhere.
    public func formatted(_ style: Date.FormatStyle) -> String {
        var style = style
        style.timeZone = .gmt
        return utcMidnight.formatted(style)
    }

    private var utcMidnight: Date { Date(timeIntervalSince1970: Double(number) * 86_400) }

    private static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()
}
