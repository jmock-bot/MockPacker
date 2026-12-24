import Foundation
import MockPackerContracts
import MockPackerData
import MockPackerShell
import MockPackerTripUI

extension TripDataError {
    /// Wording for the trip screens. Unexpected errors get a general message, so server
    /// details never reach the screen.
    init(_ error: any Error) {
        self = switch error {
        case let known as TripDataError: known
        case RepositoryError.unauthenticated: TripDataError("Your session has ended. Sign in again.")
        case RepositoryError.accessDenied: TripDataError("Your role on this trip doesn’t allow that.")
        case RepositoryError.revokedMembership: TripDataError("You’re no longer on this trip.")
        case RepositoryError.missingCapability:
            TripDataError("That isn’t available in the app yet. Use the MockPacker website.")
        case RepositoryError.conflict: TripDataError("This changed somewhere else. Refresh and try again.")
        case RepositoryError.unavailable: TripDataError("Couldn’t reach MockPacker. Check your connection and try again.")
        case InvitationFailure.expired: TripDataError("That invitation has expired. Ask the organizer for a new one.")
        case InvitationFailure.used: TripDataError("That invitation was already used. Ask the organizer for a new one.")
        case InvitationFailure.invalid: TripDataError("That invitation code doesn’t work. Check it, or ask the organizer for a new one.")
        default: TripDataError("Something went wrong. Please try again.")
        }
    }

    static func rewording<T>(_ work: () async throws -> T) async throws -> T {
        do {
            return try await work()
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw TripDataError(error)
        }
    }
}

extension UUID {
    /// The screens carry IDs as text.
    init(screenID text: String) throws {
        guard let id = UUID(uuidString: text) else { throw RepositoryError.invalidInput }
        self = id
    }
}

extension TripBackend {
    /// Joins a trip. A code the server doesn't accept always gets an invitation message.
    func redeem(typed text: String, userID: UUID) async throws -> Trip {
        // People paste codes with spaces or capitals around them.
        let code = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard let code = try? InviteCode(code) else { throw InvitationFailure.invalid }
        let id: UUID
        do {
            id = try await services(nil).redeem(code, userID: userID)
        } catch RepositoryError.invalidInput {
            throw InvitationFailure.invalid
        }
        return try await services(id).trip(in: TripScope(userID: userID, tripID: id))
    }
}
