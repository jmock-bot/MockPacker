import Foundation
import MockPackerContracts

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
  private func validatePath(_ path: String, in scope: Scope) throws {
    let parts = path.components(separatedBy: "/")
    guard parts.count >= 2, let trip = scope.trip, UUID(uuidString: parts[0]) == trip,
      parts.allSatisfy({
        $0.range(of: #"^[a-zA-Z0-9._-]+$"#, options: .regularExpression) != nil && $0 != "."
          && $0 != ".."
      })
    else { throw ServiceError.invalidInput }
  }
  func signedPhoto(path: String, in scope: Scope) async throws -> URL {
    struct Result: Decodable { let signedURL: String }
    try validatePath(path, in: scope)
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
  func privateURL(path: String, in scope: Scope, now: Date = Date()) async throws -> URL {
    try validatePath(path, in: scope)
    _ = try await verifyMembership(in: scope)
    if let (expiry, url) = signedCache[path], expiry > now { return url }
    let signed = try await signedPhoto(path: path, in: scope)
    if signedCache.count >= 64 { signedCache.removeAll() }
    signedCache[path] = (now.addingTimeInterval(840), signed)
    return signed
  }
  func deletePhoto(path: String, in scope: Scope) async throws {
    try validatePath(path, in: scope)
    _ = try await verifyMembership(in: scope)
    signedCache[path] = nil
    _ = try await request(scope, "storage/v1/object/trip-photos/" + path, method: "DELETE")
    signedCache[path] = nil
  }
  func upload(_ photo: PhotoUpload, in scope: Scope) async throws -> String {
    try PhotoPolicy.check(photo.bytes.count, photo.mimeType)
    #if canImport(ImageIO)
      _ = try await verifyMembership(in: scope)
      return try await uploadPhoto(photo.bytes, mime: photo.mimeType, in: scope)
    #else
      throw ServiceError.missingCapability
    #endif
  }
  #if canImport(ImageIO)
    /// Upload a flattened still image. Never copy source EXIF, location, IPTC or file names.
    private func uploadPhoto(_ bytes: Data, mime: String, in scope: Scope) async throws -> String {
      try PhotoPolicy.check(bytes.count, mime)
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
      return try await storeJPEG(clean as Data, in: scope)
    }
  #endif
  // Only the ImageIO path calls this transport seam in the app.
  func storeJPEG(_ clean: Data, in scope: Scope) async throws -> String {
    let path = try scope.tripID() + "/" + UUID().uuidString + ".jpg"
    try PhotoPolicy.check(clean.count, "image/jpeg")
    _ = try await request(
      scope, "storage/v1/object/trip-photos/" + path, method: "POST", body: clean,
      mime: "image/jpeg")
    return path
  }
}
extension NativeRepositories: MediaService {
  public func uploadTripPhoto(_ photo: PhotoUpload, in scope: TripScope) async throws -> String {
    try await checked(scope) { try await api.upload(photo, in: active) }
  }
  public func signedTripPhotoURL(path: String, in scope: TripScope) async throws -> URL {
    try await checked(scope) { try await api.privateURL(path: path, in: active) }
  }
  public func deleteTripPhoto(path: String, in scope: TripScope) async throws {
    try await checked(scope) { try await api.deletePhoto(path: path, in: active) }
  }
}
