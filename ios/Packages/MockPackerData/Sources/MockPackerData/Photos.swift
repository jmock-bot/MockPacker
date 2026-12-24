import Foundation

#if canImport(ImageIO)
  import ImageIO
  import UniformTypeIdentifiers
#endif

enum PhotoPolicy {
  static let limit = 15 * 1024 * 1024
  static func check(_ size: Int, _ mime: String) throws {
    guard (1...limit).contains(size),
      ["image/jpeg", "image/png", "image/webp", "image/gif"].contains(mime)
    else { throw ServiceError.invalidInput }
  }
}
extension Gateway {
  public func signedPhoto(path: String, in scope: Scope) async throws -> URL {
    struct Result: Decodable { let signedURL: String }
    let parts = path.components(separatedBy: "/")
    guard parts.count >= 2, let trip = scope.trip, UUID(uuidString: parts[0]) == trip,
      parts.allSatisfy({
        $0.range(of: #"^[a-zA-Z0-9._-]+$"#, options: .regularExpression) != nil && $0 != "."
          && $0 != ".."
      })
    else { throw ServiceError.invalidInput }
    let bytes = try await request(
      scope, "storage/v1/object/sign/trip-photos/" + path, method: "POST",
      body: JSONEncoder().encode(["expiresIn": 900]))
    let result = try JSONDecoder().decode(Result.self, from: bytes)
    guard let parts = URLComponents(string: result.signedURL), parts.scheme == nil,
      parts.host == nil, parts.path == "/object/sign/trip-photos/" + path,
      let token = parts.queryItems?.first(where: { $0.name == "token" })?.value, !token.isEmpty
    else { throw ServiceError.invalidResponse }
    return environment.project.appendingPathComponent("storage/v1" + parts.path).appending(
      queryItems: [.init(name: "token", value: token)])
  }
  #if canImport(ImageIO)
    /// Upload a flattened still image. Never copy source EXIF, location, IPTC or file names.
    public func uploadPhoto(_ bytes: Data, mime: String, in scope: Scope) async throws -> String {
      try PhotoPolicy.check(bytes.count, mime)
      let path = try scope.tripID() + "/" + UUID().uuidString + ".jpg"
      try await validate(scope)
      let options: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 4096,
      ]
      let clean = NSMutableData()
      guard let source = CGImageSourceCreateWithData(bytes as CFData, nil),
        let type = CGImageSourceGetType(source), UTType(type as String)?.preferredMIMEType == mime,
        let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
        let destination = CGImageDestinationCreateWithData(
          clean, UTType.jpeg.identifier as CFString, 1, nil)
      else { throw ServiceError.invalidInput }
      CGImageDestinationAddImage(
        destination, image, [kCGImageDestinationLossyCompressionQuality: 0.88] as CFDictionary)
      guard CGImageDestinationFinalize(destination) else { throw ServiceError.invalidInput }
      try PhotoPolicy.check(clean.length, "image/jpeg")
      _ = try await request(
        scope, "storage/v1/object/trip-photos/" + path, method: "POST", body: clean as Data,
        mime: "image/jpeg")
      return path
    }
  #endif
}
