import MockPackerCore
import XCTest
@testable import MockPackerCollaborationUI

final class ParserTests: XCTestCase {
    private let parser = HeuristicChatImportParser()

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        Calendar.current.date(from: DateComponents(
            year: year, month: month, day: day, hour: 12))!
    }

    func testExampleChatParsesLikeTheWeb() {
        let parsed = parser.parse(
            HeuristicChatImportParser.exampleChatText, today: date(2026, 1, 1))
        XCTAssertEqual(parsed.city, "Lisbon")
        XCTAssertEqual(parsed.suggestedName, "Lisbon Getaway")
        XCTAssertEqual(parsed.travelers, ["Maya", "Jon", "Priya"])
        XCTAssertEqual(parsed.startDate, date(2026, 8, 14))
        XCTAssertEqual(parsed.endDate, date(2026, 8, 20))
        XCTAssertEqual(
            parsed.detectedActivities.map(\.label), ["Sintra day trip", "Snorkeling"])
    }

    func testPastMonthResolvesToNextYear() {
        let parsed = parser.parse(
            "Maya: heading to Denver Jan 10–12", today: date(2026, 12, 24))
        XCTAssertEqual(parsed.city, "Denver")
        XCTAssertEqual(parsed.startDate, date(2027, 1, 10))
        XCTAssertEqual(parsed.endDate, date(2027, 1, 12))
    }

    func testSplitLinesKeepsOrderAndLabelsUnknownSenders() {
        let lines = parser.splitLines("Maya: hi\njust a note\nNote: not a person")
        XCTAssertEqual(lines, [
            ImportedChatLine(authorName: "Maya", body: "hi"),
            ImportedChatLine(authorName: "Imported", body: "just a note"),
            ImportedChatLine(authorName: "Imported", body: "Note: not a person"),
        ])
    }

    func testEmptyPasteGuessesNothing() {
        let parsed = parser.parse("  \n ", today: date(2026, 1, 1))
        XCTAssertEqual(parsed.suggestedName, "Imported Trip")
        XCTAssertEqual(parsed.city, "")
        XCTAssertNil(parsed.startDate)
        XCTAssertTrue(parsed.travelers.isEmpty)
    }
}

@MainActor
final class TripCreationTests: XCTestCase {
    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        Calendar.current.date(from: DateComponents(
            year: year, month: month, day: day, hour: 12))!
    }

    func testValidationMatchesWebOrderAndWording() {
        let model = TripCreationModel(
            trips: MockCollaborationServices(), today: { self.date(2026, 12, 24) })
        model.next()
        XCTAssertEqual(model.errorMessage, "Give the trip a name.")
        XCTAssertEqual(model.step, 0)

        model.draft.name = "Lisbon Getaway"
        model.next()
        XCTAssertEqual(model.errorMessage, "Choose the departure and return dates.")

        model.draft.startDate = date(2027, 8, 20)
        model.draft.endDate = date(2027, 8, 14)
        model.next()
        XCTAssertEqual(model.errorMessage, "The return date must be after departure.")

        model.draft.startDate = date(2026, 12, 1)
        model.draft.endDate = date(2026, 12, 5)
        model.next()
        XCTAssertEqual(model.errorMessage, "The departure date is in the past.")

        model.draft.startDate = date(2027, 8, 14)
        model.draft.endDate = date(2027, 8, 20)
        model.next()
        XCTAssertNil(model.errorMessage)
        XCTAssertEqual(model.step, 1)

        model.next()
        XCTAssertEqual(model.errorMessage, "Enter the destination city.")
        model.draft.city = "Lisbon"
        model.next()
        XCTAssertEqual(model.step, 2)
    }

    func testSubmitDropsBlankTravelers() async {
        let mock = MockCollaborationServices()
        let model = TripCreationModel(trips: mock, today: { self.date(2026, 12, 24) })
        model.draft.name = "Lisbon Getaway"
        model.draft.city = "Lisbon"
        model.draft.startDate = date(2027, 8, 14)
        model.draft.endDate = date(2027, 8, 20)
        model.draft.travelers = [
            TravelerDraft(name: "Jon"), TravelerDraft(name: "  "),
        ]
        await model.submit()
        XCTAssertEqual(model.created?.name, "Lisbon Getaway")
        XCTAssertEqual(mock.createdDrafts.first?.travelers.map(\.name), ["Jon"])
    }

    func testSubmitRevalidatesFromReview() async {
        let model = TripCreationModel(
            trips: MockCollaborationServices(), today: { self.date(2026, 12, 24) })
        await model.submit()
        XCTAssertNil(model.created)
        XCTAssertEqual(model.step, 0)
        XCTAssertEqual(model.errorMessage, "Give the trip a name.")
    }

    func testDraftDefaultsMatchPackingCatalog() {
        let draft = TripDraft()
        XCTAssertEqual(draft.transport, "flight")
        XCTAssertEqual(draft.lodgingType, "hotel")
        XCTAssertTrue(Catalog.TRANSPORTS.contains("car"))
        XCTAssertTrue(Catalog.LODGING_TYPES.contains("family/friends"))
        XCTAssertFalse(Catalog.TRANSPORTS.contains("drive"))
        XCTAssertFalse(Catalog.LODGING_TYPES.contains("friends"))
        XCTAssertEqual(CollaborationSheetDefaults.transportLabel("car"), "Drive")
        XCTAssertEqual(CollaborationSheetDefaults.lodgingLabel("family/friends"), "Staying with friends")
    }

    func testSheetDefaultsMatchTheDatesThePickersShow() {
        let today = date(2026, 12, 24)
        let model = CollaborationSheetDefaults.tripCreationModel(
            trips: MockCollaborationServices(), today: { today })
        XCTAssertEqual(model.draft.startDate, today)
        XCTAssertEqual(model.draft.endDate, today)

        model.draft.name = "Lisbon Getaway"
        model.next()
        XCTAssertNil(model.errorMessage)
        XCTAssertEqual(model.step, 1)
    }

    func testSubmitSavesCatalogTransportAndLodging() async {
        let mock = MockCollaborationServices()
        let model = CollaborationSheetDefaults.tripCreationModel(
            trips: mock, today: { self.date(2026, 12, 24) })
        model.draft.name = "Road trip"
        model.draft.city = "Austin"
        model.draft.transport = "car"
        model.draft.lodgingType = "family/friends"
        await model.submit()
        XCTAssertEqual(model.created?.name, "Road trip")
        XCTAssertEqual(mock.createdDrafts.first?.transport, "car")
        XCTAssertEqual(mock.createdDrafts.first?.lodgingType, "family/friends")
        XCTAssertNotEqual(mock.createdDrafts.first?.transport, "drive")
        XCTAssertNotEqual(mock.createdDrafts.first?.lodgingType, "friends")
    }
}

@MainActor
final class ChatImportTests: XCTestCase {
    func testPreviewIsEditableAndCreateSeedsChat() async {
        let mock = MockCollaborationServices()
        let model = ChatImportModel(services: mock.services)
        model.rawText = HeuristicChatImportParser.exampleChatText
        model.parseAndContinue()
        XCTAssertEqual(model.phase, .preview)
        XCTAssertEqual(model.draft.city, "Lisbon")
        model.draft.name = "Lisbon Crew"
        await model.create()
        guard case .created(let trip, let seed) = model.phase else {
            return XCTFail("expected created phase, got \(model.phase)")
        }
        XCTAssertEqual(trip.name, "Lisbon Crew")
        XCTAssertEqual(seed, .seeded(lineCount: 4, truncatedToNewest: false))
        XCTAssertEqual(mock.seededLines.first?.authorName, "Maya")
    }

    func testMissingImportDatesStayUnsetAndBlockCreate() {
        let mock = MockCollaborationServices()
        let model = ChatImportModel(services: mock.services)
        model.rawText = "Maya: packing soon\nJon: same"
        model.parseAndContinue()
        model.draft.name = "Weekend"
        model.draft.city = "Austin"
        XCTAssertNil(model.draft.startDate)
        XCTAssertNil(model.draft.endDate)
        XCTAssertFalse(model.canCreate)
        XCTAssertEqual(model.createBlockedReason, "Choose the departure and return dates.")

        model.draft.startDate = Date().addingTimeInterval(86_400)
        XCTAssertFalse(model.canCreate)
        XCTAssertEqual(model.createBlockedReason, "Choose the departure and return dates.")

        model.draft.endDate = Date().addingTimeInterval(2 * 86_400)
        XCTAssertTrue(model.canCreate)
        XCTAssertNil(model.createBlockedReason)
    }

    func testSeedFailureIsPartialResultNotCreationFailure() async {
        let mock = MockCollaborationServices()
        mock.seedError = .offline
        let model = ChatImportModel(services: mock.services)
        model.rawText = HeuristicChatImportParser.exampleChatText
        model.parseAndContinue()
        await model.create()
        guard case .created(_, let seed) = model.phase else {
            return XCTFail("trip should exist despite seed failure")
        }
        XCTAssertEqual(seed, .failed(message: CollaborationError.offline.userMessage))
    }

    func testLongChatKeepsNewest2000Lines() async {
        let mock = MockCollaborationServices()
        let model = ChatImportModel(services: mock.services)
        model.rawText = (1...2005).map { "Maya: line \($0)" }.joined(separator: "\n")
        model.parseAndContinue()
        model.draft.city = "Lisbon"
        model.draft.startDate = Date().addingTimeInterval(86_400)
        model.draft.endDate = Date().addingTimeInterval(2 * 86_400)
        await model.create()
        guard case .created(_, let seed) = model.phase else {
            return XCTFail("expected created phase")
        }
        XCTAssertEqual(seed, .seeded(lineCount: 2000, truncatedToNewest: true))
        XCTAssertEqual(mock.seededLines.first?.body, "line 6")
    }
}

@MainActor
final class InviteTests: XCTestCase {
    func testRequestInviteBuildsJoinLink() async {
        let mock = MockCollaborationServices()
        let model = InviteModel(invites: mock, tripID: "trip-lisbon")
        model.name = "Alex"
        await model.requestInvite()
        let url = try! XCTUnwrap(model.inviteURL)
        XCTAssertTrue(url.absoluteString.hasPrefix("https://mockpacker.com/join/"))
        XCTAssertNotNil(InviteCode(url.lastPathComponent))
    }

    func testRedeemOpenCodeOnceThenUsed() async {
        let mock = MockCollaborationServices()
        let model = RedeemInviteModel(invites: mock)
        model.codeText = "0123456789abcdef01"
        await model.redeem()
        guard case .joined(let trip) = model.phase else {
            return XCTFail("expected joined")
        }
        XCTAssertEqual(trip.name, "Lisbon Getaway")

        let again = RedeemInviteModel(invites: mock)
        again.codeText = "0123456789abcdef01"
        await again.redeem()
        XCTAssertEqual(
            again.errorMessage, CollaborationError.inviteAlreadyUsed.userMessage)
    }

    func testExpiredAndUnknownCodes() async {
        let mock = MockCollaborationServices()
        let expired = RedeemInviteModel(invites: mock)
        expired.codeText = "0123456789abcdef02"
        await expired.redeem()
        XCTAssertEqual(
            expired.errorMessage, CollaborationError.inviteExpired.userMessage)

        let unknown = RedeemInviteModel(invites: mock)
        unknown.codeText = "not-a-code"
        await unknown.redeem()
        XCTAssertEqual(
            unknown.errorMessage, CollaborationError.inviteNotRecognized.userMessage)
    }

    func testPendingInviteWaitsForSignIn() async {
        let mock = MockCollaborationServices()
        let model = RedeemInviteModel(invites: mock)
        model.receive(code: "0123456789abcdef01", isSignedIn: false)
        XCTAssertEqual(model.phase, .waitingForSignIn)
        await model.signInCompleted()
        guard case .joined = model.phase else {
            return XCTFail("expected joined after sign-in")
        }
    }

    func testInviteCodeNeverPrintsItsValue() {
        let code = InviteCode("0123456789abcdef01")!
        XCTAssertEqual(code.description, "InviteCode(hidden)")
        XCTAssertFalse(String(describing: code).contains("0123"))
        XCTAssertNil(InviteCode("XYZ"))
        XCTAssertNil(InviteCode("0123456789ABCDEF01"))
    }
}

@MainActor
final class GroupTests: XCTestCase {
    func testViewerCannotChangeRolesOrRemove() async {
        let mock = MockCollaborationServices()
        let model = GroupModel(group: mock, tripID: "trip-lisbon", myRole: .viewer)
        await model.load()
        let jon = model.members.first(where: { $0.name == "Jon" })!
        await model.changeRole(of: jon, to: .viewer)
        await model.remove(jon)
        await model.load()
        XCTAssertEqual(model.members.first(where: { $0.name == "Jon" })?.role, .traveler)
    }

    func testOrganizerCanChangeRolesButNotOwners() async {
        let mock = MockCollaborationServices()
        let model = GroupModel(group: mock, tripID: "trip-lisbon", myRole: .organizer)
        await model.load()
        XCTAssertEqual(model.joinedCount, 3)
        let jon = model.members.first(where: { $0.name == "Jon" })!
        await model.changeRole(of: jon, to: .organizer)
        XCTAssertEqual(model.members.first(where: { $0.name == "Jon" })?.role, .organizer)

        let maya = model.members.first(where: { $0.name == "Maya" })!
        await model.changeRole(of: maya, to: .viewer)
        await model.remove(maya)
        await model.load()
        XCTAssertEqual(model.members.first(where: { $0.name == "Maya" })?.role, .owner)
    }
}

@MainActor
final class ChatTests: XCTestCase {
    private func messages(_ count: Int) -> [ChatMessage] {
        let base = Date(timeIntervalSince1970: 1_800_000_000)
        return (1...count).map { index in
            ChatMessage(
                id: "msg-\(index)", authorID: "user-jon", authorName: "Jon",
                body: "message \(index)", origin: .authenticated,
                createdAt: base.addingTimeInterval(Double(index) * 60))
        }
    }

    func testLatestFirstPagingLoadsHistoryWithoutDuplicates() async {
        let mock = MockCollaborationServices(messages: messages(120))
        let model = ChatModel(
            chat: mock, tripID: "trip", myRole: .traveler,
            currentUserID: "user-jon", pageSize: 50)
        await model.refresh()
        XCTAssertEqual(model.messages.count, 50)
        XCTAssertEqual(model.messages.first?.id, "msg-71")
        XCTAssertEqual(model.messages.last?.id, "msg-120")
        XCTAssertTrue(model.hasEarlier)

        await model.loadEarlier()
        XCTAssertEqual(model.messages.count, 100)
        XCTAssertEqual(model.messages.first?.id, "msg-21")

        await model.loadEarlier()
        XCTAssertEqual(model.messages.count, 120)
        XCTAssertEqual(model.messages.first?.id, "msg-1")
        XCTAssertFalse(model.hasEarlier)
        XCTAssertEqual(Set(model.messages.map(\.id)).count, 120)
    }

    func testForegroundRefreshMergesNewMessages() async {
        let mock = MockCollaborationServices(messages: messages(3))
        let model = ChatModel(
            chat: mock, tripID: "trip", myRole: .traveler, currentUserID: "user-jon")
        await model.refresh()
        mock.receive(ChatMessage(
            id: "msg-4", authorID: "user-maya", authorName: "Maya",
            body: "while you were away", origin: .authenticated,
            createdAt: Date(timeIntervalSince1970: 1_800_100_000)))
        await model.refresh()
        XCTAssertEqual(model.messages.map(\.id), ["msg-1", "msg-2", "msg-3", "msg-4"])
    }

    func testViewerCannotPost() async {
        let mock = MockCollaborationServices()
        let model = ChatModel(
            chat: mock, tripID: "trip", myRole: .viewer, currentUserID: "user-sam")
        model.draft = "hello"
        await model.send()
        XCTAssertEqual(
            model.errorMessage, CollaborationError.viewerCannotPost.userMessage)
        XCTAssertEqual(model.draft, "hello")
    }

    func testForegroundRefreshFollowsPagesUntilOverlap() async {
        let all = messages(45)
        let mock = MockCollaborationServices(messages: Array(all.prefix(20)))
        let model = ChatModel(
            chat: mock, tripID: "trip", myRole: .traveler,
            currentUserID: "user-jon", pageSize: 20)
        await model.refresh()
        XCTAssertEqual(model.messages.count, 20)

        for msg in all.dropFirst(20) {
            mock.receive(msg)
        }

        await model.refresh()
        XCTAssertEqual(model.messages.map(\.id), all.map(\.id))
        XCTAssertEqual(Set(model.messages.map(\.id)).count, 45)
    }

    func testSendGuardsDuplicatesAndPreservesTypedDraft() async {
        final class SuspendedChat: ChatServicing, @unchecked Sendable {
            private let lock = NSLock()
            private var continuation: CheckedContinuation<ChatMessage, Error>?
            private var startedContinuation: CheckedContinuation<Void, Never>?
            private(set) var sendCount = 0

            func page(tripID: String, before cursor: ChatCursor?, limit: Int) async throws -> ChatPage {
                ChatPage(messages: [], nextCursor: nil)
            }

            func send(tripID: String, body: String) async throws -> ChatMessage {
                lock.withLock { sendCount += 1 }
                return try await withCheckedThrowingContinuation { cont in
                    let starter = lock.withLock { () -> CheckedContinuation<Void, Never>? in
                        continuation = cont
                        let s = startedContinuation
                        startedContinuation = nil
                        return s
                    }
                    starter?.resume()
                }
            }

            func waitUntilStarted() async {
                let alreadyStarted = lock.withLock { continuation != nil }
                if alreadyStarted { return }
                await withCheckedContinuation { cont in
                    let shouldResume = lock.withLock { () -> Bool in
                        if continuation != nil { return true }
                        startedContinuation = cont
                        return false
                    }
                    if shouldResume { cont.resume() }
                }
            }

            func finish(body: String) {
                let cont = lock.withLock { () -> CheckedContinuation<ChatMessage, Error>? in
                    let c = continuation
                    continuation = nil
                    return c
                }
                cont?.resume(returning: ChatMessage(
                    id: "sent-1", authorID: "user-jon", authorName: "Jon",
                    body: body, origin: .authenticated, createdAt: Date()))
            }
        }

        let service = SuspendedChat()
        let model = ChatModel(
            chat: service, tripID: "trip", myRole: .traveler, currentUserID: "user-jon")
        model.draft = "first message"
        let firstTask = Task { await model.send() }
        await service.waitUntilStarted()
        // A second tap while in flight is ignored, and typing a new draft is preserved.
        model.draft = "typing next message"
        await model.send()
        service.finish(body: "first message")
        await firstTask.value

        XCTAssertEqual(service.sendCount, 1)
        XCTAssertEqual(model.draft, "typing next message")
        XCTAssertEqual(model.messages.map(\.body), ["first message"])
    }

    func testOriginMappingDistinguishesImported() {
        XCTAssertEqual(ChatMessage.origin(kind: "system", authorID: nil), .system)
        XCTAssertEqual(ChatMessage.origin(kind: "message", authorID: nil), .imported)
        XCTAssertEqual(
            ChatMessage.origin(kind: "message", authorID: "user-1"), .authenticated)
    }
}
