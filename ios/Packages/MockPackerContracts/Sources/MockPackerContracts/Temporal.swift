import Foundation

public enum ContractValidationError: Error, Equatable, Sendable {
    case invalidDate, invalidTimestamp, invalidCursor, invalidInviteCode, invalidPageSize
}

/// A civil date in the destination's calendar, never a UTC midnight instant.
public struct LocalDate: Codable, Hashable, Comparable, Sendable, CustomStringConvertible {
    public let rawValue: String
    public init(_ value: String) throws {
        let chars = Array(value.utf8)
        guard chars.count == 10, chars[4] == 45, chars[7] == 45,
              chars.enumerated().allSatisfy({ $0.offset == 4 || $0.offset == 7 || (48...57).contains($0.element) }),
              let year = Int(String(value.prefix(4))), (1...9999).contains(year),
              let month = Int(String(value.dropFirst(5).prefix(2))), (1...12).contains(month),
              let day = Int(String(value.suffix(2))) else { throw ContractValidationError.invalidDate }
        let leap = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
        let lengths = [31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
        guard (1...lengths[month - 1]).contains(day) else { throw ContractValidationError.invalidDate }
        rawValue = value
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        do { try self.init(c.decode(String.self)) }
        catch { throw DecodingError.dataCorruptedError(in: c, debugDescription: "Invalid civil date") }
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(rawValue)
    }
    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
    public var description: String { rawValue }
}

/// Preserve the exact wire value, including microseconds, for keyset paging.
/// A Date can be used for display, but not to reconstruct a chat cursor.
public struct DatabaseTimestamp: Codable, Hashable, Sendable, CustomStringConvertible {
    public let rawValue: String
    public init(_ value: String) throws {
        // PostgREST/Netlify send ISO 8601 with an explicit zone.
        let pattern = #"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{1,9})?(Z|[+-]\d{2}:\d{2})$"#
        guard value.range(of: pattern, options: .regularExpression) != nil,
              (try? LocalDate(String(value.prefix(10)))) != nil,
              let timeHour = Int(value.dropFirst(11).prefix(2)), (0...23).contains(timeHour),
              let minute = Int(value.dropFirst(14).prefix(2)), (0...59).contains(minute),
              let second = Int(value.dropFirst(17).prefix(2)), (0...59).contains(second),
              Self.parse(value) != nil else { throw ContractValidationError.invalidTimestamp }
        rawValue = value
    }
    private static func parse(_ value: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let result = f.date(from: value) { return result }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: value)
    }
    public var date: Date? { Self.parse(rawValue) }
    public var description: String { rawValue }
    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        do { try self.init(c.decode(String.self)) }
        catch { throw DecodingError.dataCorruptedError(in: c, debugDescription: "Invalid zoned timestamp") }
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(rawValue)
    }
}
