import Foundation
import MockPackerContracts

/// The live services for one signed-in person. A Gateway serves one trip at a time and
/// opening another trip stops it, so each trip gets its own. That lets the trip list,
/// the open trip and a trip being created load at the same time.
public actor LiveTripServices: AtomicTripCreationService {
  private let userID: UUID
  private let makeGateway: @Sendable () -> Gateway
  private var opened: [UUID?: NativeRepositories] = [:]

  public init(userID: UUID, session: NativeSession) {
    self.init(userID: userID) { Gateway(session: session) }
  }
  init(userID: UUID, makeGateway: @escaping @Sendable () -> Gateway) {
    self.userID = userID
    self.makeGateway = makeGateway
  }

  /// Services for one trip, or for the trip list when `nil`.
  public func services(for trip: UUID?) async throws -> NativeRepositories {
    // A rejected request closes its Gateway, so check before using one again.
    if let known = opened[trip], (try? await known.api.validate(known.active)) != nil {
      return known
    }
    let gateway = makeGateway()
    let scope: Scope
    do { scope = try await gateway.activate(trip: trip) } catch is URLError {
      throw RepositoryError.unavailable
    }
    guard scope.user == userID else { throw RepositoryError.unauthenticated }
    let services = NativeRepositories(gateway: gateway, scope: scope)
    opened[trip] = services
    return services
  }

  public func create(_ request: CreateTripRequest, userID: UUID) async throws -> UUID {
    let account = try await services(for: nil)
    return try await account.account(userID) {
      try await account.api.createTrip(request, in: account.active)
    }
  }
}
