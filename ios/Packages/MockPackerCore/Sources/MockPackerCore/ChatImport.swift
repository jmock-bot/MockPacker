import Foundation

public struct ParsedChatLine: Sendable {
  public let sender: String?
  public let body: String
}
public struct DetectedActivity: Codable, Sendable {
  public let label, kind: String
}
public struct ParsedChatImport: Sendable {
  public let suggestedName, city: String
  public let startDate, endDate: String?
  public let travelers: [String]
  public let detectedActivities: [DetectedActivity]
}
private func matches(_ pattern: String, _ text: String) -> [[String]] {
  // Only static expressions and fixed destination triggers are compiled.
  let regex = try! NSRegularExpression(pattern: pattern)
  return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).map { match in
    (0..<match.numberOfRanges).map { index in
      guard let range = Range(match.range(at: index), in: text) else { return "" }
      return String(text[range])
    }
  }
}
private let months = "jan feb mar apr may jun jul aug sep oct nov dec".components(separatedBy: " ")
private func dates(_ text: String, _ today: String) -> (String?, String?) {
  let month = "(" + months.joined(separator: "|") + #")[a-z]*\.?"#
  let pattern =
    #"(?i)\b"# + month + #"\s+([0-9]{1,2})(?:\s*(?:st|nd|rd|th)?\s*(?:–|—|-|to|through)\s*(?:"#
    + month + #"\s+)?([0-9]{1,2}))?"#
  guard let m = matches(pattern, text).first, let first = months.firstIndex(of: m[1].lowercased()),
    let day = Int(m[2]), day > 0, let year = Int(today.prefix(4))
  else { return (nil, nil) }
  let last = months.firstIndex(of: m[3].lowercased()) ?? first
  func iso(_ y: Int, _ mo: Int, _ d: Int) -> String {
    String(format: "%04d-%02d-%02d", y, mo + 1, d)
  }
  let candidate = addDays(iso(year, first, 1), day - 1) ?? ""
  let y = year + (candidate < today ? 1 : 0)
  return (iso(y, first, day), iso(y + (last < first ? 1 : 0), last, Int(m[4]) ?? day))
}
private func cityName(_ text: String) -> String {
  func month(_ s: String) -> Bool { months.contains { s.lowercased().hasPrefix($0) } }
  for trigger in ["heading to", "going to", "trip to", "flying to", "doing", "in"] {
    for m in matches(
      #"(?<!day )\b"# + trigger + #"\s+([A-Z][a-zA-Z']+(?:\s[A-Z][a-zA-Z']+){0,2})"#, text)
    {
      var words = m[1].components(separatedBy: .whitespacesAndNewlines)
      while words.count > 1, let last = words.last, month(last) { words.removeLast() }
      let name = words.joined(separator: " ")
      if !month(name) && !["I", "We", "You", "The"].contains(name) { return name }
    }
  }
  return ""
}
private func lines(_ raw: String) -> [String] {
  raw.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n").map {
    $0.trimmingCharacters(in: .whitespacesAndNewlines)
  }.filter { !$0.isEmpty }
}
private func parseLine(_ line: String) -> ParsedChatLine {
  if let m = matches(#"^([A-Z][A-Za-z'.-]{1,20}):\s*(.+)$"#, line).first,
    !["ok", "yes", "no", "note", "system", "update"].contains(m[1].lowercased())
  {
    return .init(sender: m[1], body: m[2].trimmingCharacters(in: .whitespacesAndNewlines))
  }
  return .init(sender: nil, body: line)
}
public func splitChatLines(_ raw: String) -> [ParsedChatLine] { lines(raw).map(parseLine) }
public func parseChatImport(_ raw: String, today: String = todayIso()) -> ParsedChatImport {
  let input = lines(raw)
  let text = input.joined(separator: " ")
  let (start, end) = dates(text, today)
  let city = cityName(text)
  var people = [String]()
  for line in input {
    if let name = parseLine(line).sender,
      !people.contains(where: { $0.lowercased() == name.lowercased() })
    {
      people.append(name)
    }
    if people.count == 10 { break }
  }
  var activities = [DetectedActivity]()
  if let m = matches(#"day trip to ([A-Z][a-zA-Z']+)"#, text).first {
    activities.append(.init(label: m[1] + " day trip", kind: "sightseeing"))
  }
  let rules = [
    (#"(?i)\bsnorkel"#, "beach", "Snorkeling"),
    (#"(?i)\bdiving\b|\bscuba\b"#, "beach", "Diving"),
    (#"(?i)\bhik(e|ing)\b"#, "hiking", "Hiking"),
    (#"(?i)\bski(ing)?\b"#, "skiing", "Skiing"),
    (#"(?i)\bbeach\b"#, "beach", "Beach day"),
    (#"(?i)\bpool\b"#, "pool", "Pool"),
    (#"(?i)\bgolf"#, "golf", "Golf"),
    (#"(?i)\bcamp(ing)?\b"#, "camping", "Camping"),
    (#"(?i)\bwedding\b"#, "wedding", "Wedding"),
    (#"(?i)\bformal dinner\b|\bfancy dinner\b"#, "formal_dinner", "Formal dinner"),
    (#"(?i)\bconcert\b"#, "concert", "Concert"),
    (#"(?i)\bmuseum\b|\bsightsee"#, "sightseeing", "Sightseeing"),
    (#"(?i)\bshopping\b"#, "shopping", "Shopping"),
    (#"(?i)\btheme park\b"#, "theme_park", "Theme park"),
    (#"(?i)\bkayak"#, "outdoor", "Kayaking"),
  ]
  for (pattern, kind, label) in rules {
    if !matches(pattern, text).isEmpty { activities.append(.init(label: label, kind: kind)) }
    if activities.count == 4 { break }
  }
  return .init(
    suggestedName: city.isEmpty ? "Imported Trip" : city + " Getaway", city: city, startDate: start,
    endDate: end, travelers: people, detectedActivities: activities)
}
