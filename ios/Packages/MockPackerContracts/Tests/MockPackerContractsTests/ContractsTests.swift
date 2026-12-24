import Foundation
import XCTest
@testable import MockPackerContracts

final class ContractsTests: XCTestCase {
    private func fixtures() throws -> [String: Any] {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "rows", withExtension: "json"))
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    }
    private func decode<T: Decodable>(_ type: T.Type, _ fixture: String) throws -> T {
        let object = try XCTUnwrap(try fixtures()[fixture])
        return try JSONDecoder().decode(type, from: JSONSerialization.data(withJSONObject: object))
    }
    func testEveryReadProjectionDecodesRepresentativeWireFixture() throws {
        _ = try decode(Profile.self, "Profile")
        _ = try decode(Trip.self, "Trip")
        _ = try decode(TripStop.self, "TripStop")
        _ = try decode(TripMember.self, "TripMember")
        _ = try decode(Activity.self, "Activity")
        _ = try decode(PackingItem.self, "PackingItem")
        _ = try decode(Outfit.self, "Outfit")
        _ = try decode(Theme.self, "Theme")
        _ = try decode(Vote.self, "Vote")
        _ = try decode(Photo.self, "Photo")
        _ = try decode(CommentRow.self, "CommentRow")
        _ = try decode(Reaction.self, "Reaction")
        _ = try decode(Shipment.self, "Shipment")
        _ = try decode(NotificationRow.self, "NotificationRow")
        _ = try decode(FeedEntry.self, "FeedEntry")
        _ = try decode(ChatMessage.self, "ChatMessage")
        _ = try decode(WeatherDay.self, "WeatherDay")
        _ = try decode(ProductResult.self, "ProductResult")
    }
    func testInviteCodeNeverPersistsInMemberProjection() throws {
        let member = try decode(TripMember.self, "TripMember")
        let data = try JSONEncoder().encode(member)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertNil(json["invite_code"])
        XCTAssertEqual(member.role, .organizer)
        XCTAssertNil(member.userID)
    }
    func testNullableOmittedFieldsAndUnknownRoleFailsClosed() throws {
        var member = try XCTUnwrap(try fixtures()["TripMember"] as? [String: Any])
        member.removeValue(forKey: "invite_code")
        member.removeValue(forKey: "email")
        let data = try JSONSerialization.data(withJSONObject: member)
        XCTAssertNil(try JSONDecoder().decode(TripMember.self, from: data).email)
        member["role"] = "unrecognized"
        XCTAssertThrowsError(try JSONDecoder().decode(TripMember.self, from: JSONSerialization.data(withJSONObject: member)))
    }
    func testCivilDateValidatesWithoutTimezoneShift() throws {
        XCTAssertEqual(try LocalDate("2028-02-29").rawValue, "2028-02-29")
        XCTAssertThrowsError(try LocalDate("2027-02-29"))
        XCTAssertThrowsError(try LocalDate("2026-13-01"))
        XCTAssertThrowsError(try LocalDate("2026-1-01"))
        XCTAssertThrowsError(try LocalDate("0000-01-01"))
        XCTAssertTrue(try LocalDate("2026-12-31") < LocalDate("2027-01-01"))
        let date = try LocalDate("2027-02-18")
        XCTAssertEqual(try JSONDecoder().decode(LocalDate.self, from: JSONEncoder().encode(date)), date)
    }
    func testChatCursorKeepsMicrosecondTimestampAndStableID() throws {
        let message = try decode(ChatMessage.self, "ChatMessage")
        let cursor = try ChatCursor(createdAt: message.createdAt, id: message.id)
        XCTAssertEqual(cursor.createdAt.rawValue, "2026-12-24T16:00:01.123456+00:00")
        XCTAssertEqual(cursor.id, message.id)
        XCTAssertNotNil(cursor.createdAt.date)
        XCTAssertEqual(try JSONDecoder().decode(DatabaseTimestamp.self, from: JSONEncoder().encode(cursor.createdAt)), cursor.createdAt)
        XCTAssertThrowsError(try DatabaseTimestamp("2026-12-24T99:00:00Z"))
        XCTAssertThrowsError(try ChatCursor(createdAt: DatabaseTimestamp("2026-12-24T16:00:01+01:00"), id: message.id))
    }
    func testRPCImportPayloadAndInviteRedaction() throws {
        let line = ImportedLine(sender: "Fixture Speaker", body: "Meet near the lobby")
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(line)) as? [String: Any])
        XCTAssertEqual(json["author_name"] as? String, "Fixture Speaker")
        XCTAssertNil(json["author_id"])
        XCTAssertNil(json["created_at"])
        let code = try InviteCode("test_invitation")
        XCTAssertFalse(String(describing: code).contains(code.value))
        XCTAssertFalse(String(reflecting: code).contains(code.value))
        var dumped = ""
        dump(["invite": code], to: &dumped)
        XCTAssertFalse(dumped.contains(code.value))
        XCTAssertThrowsError(try InviteCode("not a code"))
    }
    func testPackingPatchOmitsUnchangedAndClearsExplicitly() throws {
        let patch = PackingItemPatch(packed: false, notes: .clear, store: .set("Fixture Store"))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(patch)) as? [String: Any])
        XCTAssertEqual(json["packed"] as? Bool, false)
        XCTAssertTrue(json["notes"] is NSNull)
        XCTAssertEqual(json["store"] as? String, "Fixture Store")
        XCTAssertNil(json["member_id"])
        XCTAssertNil(json["user_id"])
        XCTAssertNil(json["trip_id"])
        XCTAssertEqual(json.count, 3)
    }
    func testPackingDraftAndTripDraftDoNotIncludeServerIdentity() throws {
        let packing = PackingItemDraft(name: "Fixture bag", category: "travel")
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(packing)) as? [String: Any])
        XCTAssertNil(json["created_by"])
        XCTAssertNil(json["trip_id"])
        XCTAssertEqual(json["last_minute"] as? Bool, false)
        XCTAssertEqual(json["qty"] as? Int, 1)
        let trip = TripDraft(name: "Fixture trip", tripType: .group, city: "Example", region: "", country: "US",
                             startDate: try LocalDate("2027-02-18"), endDate: try LocalDate("2027-02-20"), travelersCount: 2)
        let tripJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(trip)) as? [String: Any])
        XCTAssertEqual(tripJSON["trip_type"] as? String, "group")
        XCTAssertNil(tripJSON["owner_id"])
    }
    func testPackingDraftKeepsShoppingDetails() throws {
        let draft = PackingItemDraft(name: "Fixture bag", category: "travel", productURL: "https://example.com/bag",
                                     store: "Fixture Store", estPrice: 19.5)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(draft)) as? [String: Any])
        XCTAssertEqual(json["product_url"] as? String, "https://example.com/bag")
        XCTAssertEqual(json["store"] as? String, "Fixture Store")
        XCTAssertEqual(json["est_price"] as? Double, 19.5)
    }
    func testPageAndCapabilityGuards() throws {
        XCTAssertThrowsError(try PageRequest(offset: -1))
        XCTAssertThrowsError(try PageRequest(limit: 501))
        let capability = BackendCapabilities(membershipAndChat: true, linkConstraints: true)
        XCTAssertTrue(capability.supportsNativeBaseline)
        XCTAssertFalse(capability.atomicPackingReplay)
        XCTAssertFalse(capability.atomicTripCreation)
    }
    func testPackingRequestCarriesAbsoluteValueAndStableRevision() throws {
        let key = ChecklistKey(user: UUID(), trip: UUID())
        let request = PackingRequest(id: UUID(), key: key, item: UUID(), value: false, expectedRevision: 42)
        XCTAssertEqual(try JSONDecoder().decode(PackingRequest.self, from: JSONEncoder().encode(request)), request)
        XCTAssertEqual(request.expectedRevision, 42)
        XCTAssertFalse(request.value)
    }
}
