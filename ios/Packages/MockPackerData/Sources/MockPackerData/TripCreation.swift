import Crypto
import Foundation
import MockPackerContracts

/// A caller retains its draft and request UUID. Persist a receipt, never raw chat.
/// Without a server, creation stays unavailable.
public actor TripCreation: AtomicTripCreationService {
  private struct Receipt: Codable {
    let digest: Data
    var trip: UUID?
  }
  private let directory: URL
  private let user: UUID
  private let remote: (any AtomicTripCreationService)?
  private var pending = Set<UUID>()
  public init(userID: UUID, directory: URL) {
    self.user = userID
    self.directory = directory
    remote = nil
  }
  public init(userID: UUID, directory: URL, server: LiveTripServices) {
    self.user = userID
    self.directory = directory
    remote = server
  }
  init(userID: UUID, directory: URL, fixture: any AtomicTripCreationService) {
    self.user = userID
    self.directory = directory
    remote = fixture
  }
  public func create(_ request: CreateTripRequest, userID: UUID) async throws -> UUID {
    try Task.checkCancellation()
    guard user == userID else { throw RepositoryError.staleScope }
    guard let remote else { throw RepositoryError.missingCapability }
    let trip = request.trip
    func nonempty(_ text: String) -> Bool {
      !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    guard trip.startDate <= trip.endDate, nonempty(trip.name), trip.travelersCount > 0,
      request.members.allSatisfy({ $0.role != .owner && nonempty($0.name) }),
      request.activities.allSatisfy({
        nonempty($0.name) && ($0.date.map { (trip.startDate...trip.endDate).contains($0) } ?? true)
      }),
      request.packingItems.allSatisfy({ $0.qty > 0 && nonempty($0.name) }),
      request.importedChat.count <= 2000, request.importedChat.allSatisfy({ nonempty($0.body) })
    else { throw RepositoryError.invalidInput }
    let id = request.requestID
    guard pending.insert(id).inserted else { throw RepositoryError.conflict }
    defer { pending.remove(id) }
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    let digest = Data(SHA256.hash(data: try encoder.encode(request)))
    let dir = directory.appendingPathComponent(user.uuidString, isDirectory: true)
    try FileManager.default.createDirectory(
      at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    let file = dir.appendingPathComponent(id.uuidString + ".json")
    func persist(_ trip: UUID?) throws {
      var options: Data.WritingOptions = [.atomic]
      #if os(iOS)
        options.insert(.completeFileProtection)
      #endif
      try encoder.encode(Receipt(digest: digest, trip: trip)).write(to: file, options: options)
    }
    if FileManager.default.fileExists(atPath: file.path) {
      let receipt = try JSONDecoder().decode(Receipt.self, from: Data(contentsOf: file))
      guard receipt.digest == digest else { throw RepositoryError.conflict }
      if let trip = receipt.trip { return trip }
    } else {
      try persist(nil)
    }
    // An ambiguous result leaves the original digest pending. Re-submit only
    // the same request; the atomic service owns authorization and deduplication.
    let result = try await remote.create(request, userID: userID)
    try persist(result)
    try Task.checkCancellation()
    return result
  }
}
