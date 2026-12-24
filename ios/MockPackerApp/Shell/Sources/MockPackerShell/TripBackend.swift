import Foundation
import MockPackerContracts

public typealias TripServices = TripService & PackingService & PlanningService & ShipmentService & CollaborationService

/// The trip services for one signed-in person. `AppComposition` chooses which.
public struct TripBackend: Sendable {
    /// Services that may be used for one trip, or for the trip list when `nil`.
    /// The live services only work for the trip they were opened for.
    public let services: @Sendable (_ trip: UUID?) async throws -> any TripServices
    /// `nil` until the server can create a trip in one step (issue #16).
    public let creation: (any AtomicTripCreationService)?

    public init(
        services: @escaping @Sendable (UUID?) async throws -> any TripServices,
        creation: (any AtomicTripCreationService)?
    ) {
        self.services = services
        self.creation = creation
    }

    public static func sample(for user: SignedInUser) -> TripBackend {
        let sample = SampleTripServices(user: user)
        return TripBackend(services: { _ in sample }, creation: sample)
    }
}

/// Reads every page of a list.
public func allPages<Row: Sendable>(
    size: Int = 100, _ load: (PageRequest) async throws -> [Row]
) async throws -> [Row] {
    var rows: [Row] = []
    while true {
        let page = try await load(PageRequest(offset: rows.count, limit: size))
        rows += page
        if page.count < size { return rows }
    }
}
