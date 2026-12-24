import Foundation

private func formatter(_ pattern: String, _ zone: TimeZone = .gmt) -> DateFormatter {
  let f = DateFormatter()
  f.locale = Locale(identifier: "en_US_POSIX")
  f.calendar = Calendar(identifier: .gregorian)
  f.timeZone = zone
  f.dateFormat = pattern
  return f
}
private func date(_ iso: String) -> Date? {
  formatter("yyyy-MM-dd").date(from: String(iso.prefix(10)))
}
public func todayIso(_ now: Date = Date(), zone: TimeZone = .current) -> String {
  formatter("yyyy-MM-dd", zone).string(from: now)
}
public func daysUntil(_ iso: String?, today: String = todayIso()) -> Int? {
  guard let iso, let start = date(today), let end = date(iso) else { return nil }
  return Int(end.timeIntervalSince(start) / 86400)
}
public func addDays(_ iso: String, _ n: Int) -> String? {
  guard let start = date(iso) else { return nil }
  return todayIso(start.addingTimeInterval(Double(n) * 86400), zone: .gmt)
}
public func eachDay(_ start: String, _ end: String) -> [String] {
  guard let days = daysUntil(end, today: start), days >= 0 else { return [] }
  return (0...min(59, days)).compactMap { addDays(start, $0) }
}
private func timestamp(_ iso: String) -> Date? {
  let f = ISO8601DateFormatter()
  if iso.contains(".") { f.formatOptions.insert(.withFractionalSeconds) }
  return f.date(from: iso)
}
public func shortDate(_ iso: String?, zone: TimeZone = .current) -> String {
  guard let iso, !iso.isEmpty else { return "—" }
  let civil = iso.count == 10
  guard let d = civil ? date(iso) : timestamp(iso) else { return "Invalid Date" }
  return formatter("MMM d, yyyy", civil ? .gmt : zone).string(from: d)
}
public func weekday(_ iso: String) -> String {
  date(iso).map { formatter("EEE").string(from: $0) } ?? "Invalid Date"
}
public func dayLabel(_ iso: String) -> String {
  date(iso).map { formatter("EEEE, MMM d").string(from: $0) } ?? "Invalid Date"
}
public func money(_ n: Double?) -> String {
  guard let n else { return "—" }
  let f = NumberFormatter()
  f.locale = Locale(identifier: "en_US")
  f.numberStyle = .currency
  f.roundingMode = .halfUp
  return f.string(from: NSNumber(value: n)) ?? "—"
}
public func parseMoney(_ raw: String) -> Double? {
  let cleaned = raw.filter { "0123456789.".contains($0) }
  guard let range = cleaned.range(of: #"^([0-9]+\.?[0-9]*|\.[0-9]+)"#, options: .regularExpression),
    let n = Double(cleaned[range]), n.isFinite
  else { return nil }
  return (n * 100).rounded() / 100
}
public func clampQty(_ raw: String, fallback: Int = 1) -> Int {
  let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
  guard let r = s.range(of: #"^\+?[0-9]+"#, options: .regularExpression), let n = Double(s[r]),
    n.isFinite, n > 0
  else { return fallback }
  return Int(min(99, n))
}
public func clampQty(_ n: Double, fallback: Double = 1) -> Double {
  n.isFinite && n > 0 ? min(n, 99) : fallback
}
public func percent(_ n: Double) -> String { "\(rounded(min(100,max(0,n))))%" }
public func timeAgo(_ iso: String, now: Date = Date()) -> String {
  guard let d = timestamp(iso) else { return "NaNd ago" }
  let mins = rounded(now.timeIntervalSince(d) / 60)
  if mins < 1 { return "just now" }
  if mins < 60 { return "\(mins)m ago" }
  let hours = rounded(Double(mins) / 60)
  if hours < 24 { return "\(hours)h ago" }
  let days = rounded(Double(hours) / 24)
  return days == 1 ? "yesterday" : "\(days)d ago"
}
