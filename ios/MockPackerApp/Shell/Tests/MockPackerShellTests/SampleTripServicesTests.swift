import Foundation
import MockPackerContracts
import Testing
@testable import MockPackerShell

struct SampleTripServicesTests {
    private let user = PreviewAuthClient.sampleUser
    private let services = SampleTripServices(user: PreviewAuthClient.sampleUser)

    private func scope() async throws -> TripScope {
        let trip = try #require(try await services.trips(userID: user.id, page: PageRequest()).first)
        return TripScope(userID: user.id, tripID: trip.id)
    }

    @Test func editsOnlyTheFieldsThatChanged() async throws {
        let scope = try await scope()
        let item = try #require(try await services.packingItems(in: scope, page: PageRequest()).first { $0.activityID != nil })
        try await services.updatePackingItem(id: item.id, fields: PackingItemPatch(packed: true, activityID: .clear), in: scope)
        let saved = try #require(try await services.packingItems(in: scope, page: PageRequest()).first { $0.id == item.id })
        #expect(saved.packed)
        #expect(saved.activityID == nil)
        #expect(saved.day == item.day)
        #expect(saved.memberID == item.memberID)
    }

    @Test func anInvitationWorksOnce() async throws {
        let code = try InviteCode(SampleTripServices.inviteCode)
        let trip = try await services.redeem(code, userID: user.id)
        #expect(try await services.trips(userID: user.id, page: PageRequest()).contains { $0.id == trip })
        await #expect(throws: RepositoryError.invalidInput) { try await services.redeem(code, userID: user.id) }
    }

    @Test func travelersCannotInvite() async throws {
        let trip = try await services.redeem(InviteCode(SampleTripServices.inviteCode), userID: user.id)
        let draft = MemberDraft(name: "Sam", role: .traveler, color: "#334155")
        await #expect(throws: RepositoryError.accessDenied) {
            try await services.addMember(draft, in: TripScope(userID: user.id, tripID: trip))
        }
    }

    @Test func chatPagesDoNotRepeatOrSkip() async throws {
        let scope = try await scope()
        for number in 1...5 { try await services.sendMessage("Message \(number)", in: scope) }
        var seen: [UUID] = []
        var cursor: ChatCursor?
        repeat {
            let page = try await services.chat(in: scope, before: cursor, limit: 3)
            seen += page.messages.map(\.id)
            cursor = page.nextCursor
        } while cursor != nil
        #expect(seen.count == 8)
        #expect(Set(seen).count == 8)
    }

    @Test func repeatingACreationRequestMakesOneTrip() async throws {
        let day = try LocalDate("2027-05-01")
        let draft = TripDraft(name: "Reunion", tripType: .family, city: "Austin", region: "TX", country: "United States",
                              startDate: day, endDate: day, travelersCount: 1)
        let request = CreateTripRequest(requestID: UUID(), trip: draft, members: [], activities: [], packingItems: [])
        let first = try await services.create(request, userID: user.id)
        #expect(try await services.create(request, userID: user.id) == first)
        #expect(try await services.trips(userID: user.id, page: PageRequest()).filter { $0.name == "Reunion" }.count == 1)
    }

    @Test func allPagesReadsPastTheFirst() async throws {
        let rows = try await allPages(size: 10) { page in Array((0..<25).dropFirst(page.offset).prefix(page.limit)) }
        #expect(rows == Array(0..<25))
    }
}
