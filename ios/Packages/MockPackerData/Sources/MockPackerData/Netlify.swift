import Foundation

public enum Shopping<Product: Sendable>: Sendable {
  case unavailable
  case results([Product])
}
public enum Tracking: Sendable { case manual, configuredButNotLive }
private struct Search<Product: Decodable>: Decodable {
  let ok, configured: Bool
  let results: [Product]
}
public struct Forecast: Sendable {
  public let date: String
  public let tMin, tMax, precipProb, windMax: Double?
  public let code: Int?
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
  public func search<Product: Decodable & Sendable>(
    _ text: String, in scope: Scope, as type: Product.Type
  ) async throws -> Shopping<Product> {
    let data = try await request(
      scope, "api/product-search", method: "POST", body: JSONEncoder().encode(["query": text]))
    let result = try JSONDecoder().decode(Search<Product>.self, from: data)
    guard result.ok else { throw ServiceError.invalidResponse }
    return result.configured ? .results(result.results) : .unavailable
  }
  public func tracking(carrier: String, number: String, in scope: Scope) async throws -> Tracking {
    struct Result: Decodable { let ok, configured: Bool }
    guard ["ups", "fedex", "usps", "dhl"].contains(carrier.lowercased()) else {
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
  public func weather(lat: Double, lon: Double, start: String, end: String, in scope: Scope)
    async throws -> [Forecast]
  {
    try await validate(scope)
    guard (-90...90).contains(lat), (-180...180).contains(lon), start <= end else {
      throw ServiceError.invalidInput
    }
    let query = [
      URLQueryItem(name: "lat", value: String(lat)), .init(name: "lon", value: String(lon)),
      .init(name: "start", value: start), .init(name: "end", value: end),
    ]
    let key = environment.netlify.appending(queryItems: query)
    if let (expiry, days) = weatherCache[key], expiry > Date() { return days }
    let bytes = try await request(scope, "api/weather", query: query)
    let response = try JSONDecoder().decode(Response.self, from: bytes)
    guard response.ok else { throw ServiceError.invalidResponse }
    let d = response.data.daily
    func at<T>(_ values: [T?]?, _ i: Int) -> T? {
      guard let values, values.indices.contains(i) else { return nil }
      return values[i]
    }
    let days = d.time.enumerated().map { i, date in
      Forecast(
        date: date, tMin: at(d.temperature_2m_min, i), tMax: at(d.temperature_2m_max, i),
        precipProb: at(d.precipitation_probability_max, i), windMax: at(d.windspeed_10m_max, i),
        code: at(d.weathercode, i))
    }
    weatherCache = [key: (Date().addingTimeInterval(1800), days)]
    return days
  }
}
