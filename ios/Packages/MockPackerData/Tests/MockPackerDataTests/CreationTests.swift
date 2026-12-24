import Foundation
import MockPackerContracts
import XCTest

@testable import MockPackerData

private actor Ledger: AtomicTripCreationService {
  var saved: [UUID: UUID] = [:]
  var calls = 0
  func create(_ request: CreateTripRequest, userID: UUID) throws -> UUID {
    calls += 1
    if let trip = saved[request.requestID] { return trip }
    if request.trip.name == "Denied" { throw RepositoryError.accessDenied }
    if request.trip.name == "Rollback" { throw RepositoryError.invalidResponse }
    saved[request.requestID] = UUID()
    throw RepositoryError.unavailable
  }
}
@MainActor final class CreationTests: XCTestCase {
  let user = UUID(), id = UUID()
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  func request(_ name: String = "Weekend", lines: [ImportedLine] = []) throws -> CreateTripRequest {
    let day = try LocalDate("2027-01-02")
    return .init(
      requestID: id,
      trip: .init(
        name: name, tripType: .group, city: "Austin", region: "TX", country: "US", startDate: day,
        endDate: day, travelersCount: 1), members: [], activities: [], packingItems: [],
      importedChat: lines)
  }
  func testUnknownCommitRestartAndDuplicate() async throws {
    defer { try? FileManager.default.removeItem(at: dir) }
    let ledger = Ledger()
    let input = try request(lines: [.init(sender: nil, body: "fixture-only text")])
    let first = TripCreation(userID: user, directory: dir, fixture: ledger)
    do {
      _ = try await first.create(input, userID: user)
      XCTFail()
    } catch RepositoryError.unavailable {}
    let resumed = TripCreation(userID: user, directory: dir, fixture: ledger)
    do {
      _ = try await resumed.create(request("Different"), userID: user)
      XCTFail()
    } catch RepositoryError.conflict {}
    let result = try await resumed.create(input, userID: user)
    let duplicate = try await resumed.create(input, userID: user)
    XCTAssertEqual(result, duplicate)
    let count = await ledger.calls
    XCTAssertEqual(count, 2)
    let data = try Data(
      contentsOf: dir.appendingPathComponent(user.uuidString).appendingPathComponent(
        id.uuidString + ".json"))
    XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("fixture-only text"))
  }
  func testMissingCapabilityAndWrongAccount() async throws {
    let client = TripCreation(userID: user, directory: dir)
    do {
      _ = try await client.create(request(), userID: user)
      XCTFail()
    } catch RepositoryError.missingCapability {}
    do {
      _ = try await client.create(request(), userID: UUID())
      XCTFail()
    } catch RepositoryError.staleScope {}
  }
  func testDenialRollbackAndInvalidDraft() async throws {
    defer { try? FileManager.default.removeItem(at: dir) }
    let l = Ledger()
    for name in ["Denied", "Rollback", ""] {
      let client = TripCreation(
        userID: user, directory: dir.appendingPathComponent(UUID().uuidString), fixture: l)
      do {
        _ = try await client.create(request(name), userID: user)
        XCTFail()
      } catch let e as RepositoryError {
        XCTAssertEqual(
          e, name.isEmpty ? .invalidInput : name == "Denied" ? .accessDenied : .invalidResponse)
      }
    }
    let count = await l.saved.count
    XCTAssertEqual(count, 0)
  }
}
