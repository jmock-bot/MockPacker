import Foundation
import MockPackerContracts

enum Shopping<Product: Sendable>: Sendable {
  case unavailable
  case results([Product])
}
private struct Search<Product: Decodable>: Decodable {
  let ok, configured: Bool
  let results: [Product]
}
private struct Response: Decodable {
  let ok: Bool
  let data: Payload
  struct Payload: Decodable { let daily: Daily }
  struct Daily: Decodable {
    let time: [String]
    let temperature_2m_min, temperature_2m_max, precipitation_probability_max,
      windspeed_10m_max: [Double?]?
    let weathercode: [Int?]?
  }
}
extension Gateway {
  func search<Product: Decodable & Sendable>(
    _ text: String, in scope: Scope, as type: Product.Type
  ) async throws -> Shopping<Product> {
    let data = try await request(
      scope, "api/product-search", method: "POST", body: JSONEncoder().encode(["query": text]))
    let result = try JSONDecoder().decode(Search<Product>.self, from: data)
    guard result.ok else { throw ServiceError.invalidResponse }
    return result.configured ? .results(result.results) : .unavailable
  }
  func tracking(carrier: String, number: String, in scope: Scope) async throws
    -> TrackingAvailability
  {
    struct Result: Decodable { let ok, configured: Bool }
    guard environment.netlify != nil,
      ["ups", "fedex", "usps", "dhl"].contains(carrier.lowercased())
    else {
      try await validate(scope)
      return .manual
    }
    let data = try await request(
      scope, "api/track-shipment", method: "POST",
      body: JSONEncoder().encode(["carrier": carrier, "trackingNumber": number]))
    let result = try JSONDecoder().decode(Result.self, from: data)
    guard result.ok else { throw ServiceError.invalidResponse }
    return result.configured ? .configuredButNotLive : .manual
  }
  func weather(
    lat: Double, lon: Double, start: String, end: String, in scope: Scope, now: Date = Date(),
    timeZone: TimeZone? = nil
  )
    async throws -> [WeatherDay]
  {
    try await validate(scope)
    guard (-90...90).contains(lat), (-180...180).contains(lon), start <= end else {
      throw ServiceError.invalidInput
    }
    // Civil dates are labels. UTC arithmetic avoids DST gaps while destination
    // local time prevents UTC midnight from shifting today's forecast window.
    let calendar = Calendar(identifier: .gregorian)
    let fmt = DateFormatter()
    fmt.locale = Locale(identifier: "en_US_POSIX")
    fmt.calendar = calendar
    fmt.timeZone = TimeZone(secondsFromGMT: 0)
    fmt.dateFormat = "yyyy-MM-dd"
    _ = try LocalDate(start)
    _ = try LocalDate(end)
    guard let first = fmt.date(from: start), let last = fmt.date(from: end),
      last.timeIntervalSince(first) <= 365 * 86400
    else { throw ServiceError.invalidInput }
    let dates = try (0...Int(last.timeIntervalSince(first) / 86400)).map {
      try LocalDate(fmt.string(from: first.addingTimeInterval(Double($0) * 86400)))
    }
    let destinationZone: TimeZone = {
      if let timeZone { return timeZone }
      let approxHours = max(-12, min(14, Int((lon / 15.0).rounded())))
      return TimeZone(secondsFromGMT: approxHours * 3600) ?? TimeZone(secondsFromGMT: 0)!
    }()
    let localFmt = DateFormatter()
    localFmt.locale = Locale(identifier: "en_US_POSIX")
    localFmt.calendar = calendar
    localFmt.timeZone = destinationZone
    localFmt.dateFormat = "yyyy-MM-dd"
    let lower = max(start, localFmt.string(from: now))
    let upper = min(end, localFmt.string(from: now.addingTimeInterval(15 * 86400)))
    func padded(_ days: [WeatherDay]) -> [WeatherDay] {
      let byDate = Dictionary(uniqueKeysWithValues: days.map { ($0.date, $0) })
      return dates.map { byDate[$0] ?? WeatherDay(date: $0) }
    }
    guard lower <= upper, let netlify = environment.netlify else { return padded([]) }
    let query = [
      URLQueryItem(name: "lat", value: String(lat)), .init(name: "lon", value: String(lon)),
      .init(name: "start", value: lower), .init(name: "end", value: upper),
    ]
    let key = netlify.appending(queryItems: query)
    if let (expiry, days) = weatherCache[key], expiry > now { return padded(days) }
    let bytes = try await request(scope, "api/weather", query: query)
    let response = try JSONDecoder().decode(Response.self, from: bytes)
    guard response.ok else { throw ServiceError.invalidResponse }
    let d = response.data.daily
    func at<T>(_ values: [T?]?, _ i: Int) -> T? {
      guard let values, values.indices.contains(i) else { return nil }
      return values[i]
    }
    guard Set(d.time).count == d.time.count, d.time.allSatisfy({ lower <= $0 && $0 <= upper })
    else { throw ServiceError.invalidResponse }
    let days = try d.time.enumerated().map { i, date in
      WeatherDay(
        date: try LocalDate(date), tMax: at(d.temperature_2m_max, i),
        tMin: at(d.temperature_2m_min, i),
        precipProb: at(d.precipitation_probability_max, i), windMax: at(d.windspeed_10m_max, i),
        code: at(d.weathercode, i))
    }
    weatherCache = [key: (now.addingTimeInterval(1800), days)]
    return padded(days)
  }
  func products(_ query: String, in scope: Scope) async throws -> ShoppingResult {
    let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else { throw RepositoryError.invalidInput }
    try await validate(scope)
    let now = ContinuousClock.now
    guard environment.netlify != nil else { return .unavailable }
    if let nextSearch, nextSearch > now { throw RepositoryError.unavailable }
    nextSearch = now.advanced(by: .milliseconds(500))
    switch try await search(text, in: scope, as: ProductResult.self) {
    case .results(let values): return .results(values)
    case .unavailable: return .unavailable
    }
  }
}
extension NativeRepositories: WeatherService, ShoppingService {
  public func forecast(
    latitude: Double, longitude: Double, start: LocalDate, end: LocalDate, in scope: TripScope
  ) async throws -> [WeatherDay] {
    try await checked(scope) {
      try await api.weather(
        lat: latitude, lon: longitude, start: start.rawValue, end: end.rawValue, in: active)
    }
  }
  public func search(_ query: String, in scope: TripScope) async throws -> ShoppingResult {
    try await checked(scope) { try await api.products(query, in: active) }
  }
  public func tracking(carrier: String, number: String, in scope: TripScope) async throws
    -> TrackingAvailability
  {
    try await checked(scope) {
      try await api.tracking(carrier: carrier, number: number, in: active)
    }
  }
}
