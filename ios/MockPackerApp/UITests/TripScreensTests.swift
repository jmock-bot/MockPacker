import XCTest

/// The real screens on made-up trips. No server is involved.
@MainActor
final class TripScreensTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testPackAnItem() {
        app.launch()
        app.signIn()
        app.tabBars.buttons["Packing"].tap()
        let swimsuit = app.buttons["Mark Swimsuit as packed"]
        XCTAssertTrue(swimsuit.waitForExistence(timeout: 30))
        XCTAssertEqual(swimsuit.value as? String, "Not packed")
        swimsuit.tap()
        wait(for: [expectation(for: NSPredicate(format: "value == %@", "Packed"), evaluatedWith: swimsuit)], timeout: 30)
        capture("packing")
    }

    func testPlanATrip() {
        app.launch()
        app.signIn()
        app.tabBars.buttons["Trips"].tap()
        tap(app.buttons["Plan a Trip"])
        let name = app.textFields["Trip name"]
        XCTAssertTrue(name.waitForExistence(timeout: 30))
        name.tap()
        name.typeText("Austin Weekend\n")
        capture("plan-a-trip")
        tap(app.buttons["Continue"])
        let city = app.textFields["City"]
        XCTAssertTrue(city.waitForExistence(timeout: 30))
        city.tap()
        city.typeText("Austin\n")
        for next in ["Add traveler", "Beach day"] {
            tap(app.buttons["Continue"])
            XCTAssertTrue(app.buttons[next].waitForExistence(timeout: 30))
        }
        tap(app.buttons["Continue"])
        tap(app.buttons["Create trip"])
        tap(app.buttons["Done"])
        XCTAssertTrue(text(containing: "Austin Weekend").waitForExistence(timeout: 30))
        app.tabBars.buttons["Packing"].tap()
        XCTAssertTrue(packingRows.firstMatch.waitForExistence(timeout: 30))
        capture("new-trip-packing")
    }

    func testJoinFromAnInvitationLink() throws {
        app.open(try XCTUnwrap(URL(string: "mockpacker-dev://join/0123456789abcdef0123456789abcdef")))
        XCTAssertTrue(app.staticTexts["Sign in to open your trip invitation."].waitForExistence(timeout: 30))
        // The invite sheet covers the tab bar immediately after sign-in.
        app.signIn(expectHome: false)
        let join = app.buttons.matching(identifier: "invite.redeem").firstMatch
        tap(join)
        let open = app.buttons.matching(identifier: "invite.open").firstMatch
        XCTAssertTrue(open.waitForExistence(timeout: 30), "Invitation did not reach joined state")
        capture("joined")
        open.tap()
        XCTAssertTrue(open.waitForNonExistence(timeout: 30), "Invite sheet did not dismiss")
        let home = app.descendants(matching: .any).matching(identifier: "trip.home.summary").firstMatch
        XCTAssertTrue(home.waitForExistence(timeout: 30))
        let selected = NSPredicate(format: "label CONTAINS %@", "Lisbon Getaway")
        wait(for: [expectation(for: selected, evaluatedWith: home)], timeout: 30)
    }

    func testSendAGroupMessage() {
        app.launch()
        app.signIn()
        app.tabBars.buttons["Group"].tap()
        capture("group")
        tap(app.buttons["Group chat"])
        let field = app.descendants(matching: .any).matching(NSPredicate(format: "placeholderValue == %@", "Message the group")).firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 30))
        field.tap()
        field.typeText("See you at the gate")
        app.buttons["Send message"].tap()
        XCTAssertTrue(text(containing: "You: See you at the gate").waitForExistence(timeout: 30))
        capture("chat")
    }

    private var packingRows: XCUIElementQuery {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Mark ' AND label ENDSWITH ' as packed'"))
    }

    private func text(containing part: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }

    private func tap(_ button: XCUIElement) {
        XCTAssertTrue(button.waitForExistence(timeout: 30), "\(button) is missing")
        button.tap()
    }
}
