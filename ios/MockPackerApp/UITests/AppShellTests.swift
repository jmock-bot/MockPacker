import XCTest

/// Runs against the preview configuration, so no server is involved.
@MainActor
final class AppShellTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testSignInTabsAndSignOut() {
        app.launch()
        capture("sign-in")
        app.signIn()
        let landmarks = [
            "Trips": "Join a trip with a code", "Packing": "Swimsuit", "Days": "Days isn’t ready yet",
            "Group": "Maui Beach Week", "Home": "Trip Readiness",
        ]
        for (tab, landmark) in landmarks {
            app.tabBars.buttons[tab].tap()
            XCTAssertTrue(app.staticTexts[landmark].waitForExistence(timeout: 5), "\(tab) doesn’t show “\(landmark)”")
        }
        app.tabBars.buttons["Home"].tap()
        capture("home")
        app.buttons["Account"].tap()
        app.buttons["Sign out"].tap()
        XCTAssertTrue(app.buttons["Sign in"].waitForExistence(timeout: 5))
    }

    func testAResetLinkAsksForANewPassword() throws {
        app.open(try XCTUnwrap(URL(string: "mockpacker-dev://auth/reset?code=sample")))
        XCTAssertTrue(app.secureTextFields["New password"].waitForExistence(timeout: 30))
        capture("new-password")
    }

    func testAccessibility() throws {
        app.launch()
        XCTAssertTrue(app.buttons["Sign in"].waitForExistence(timeout: 30))
        continueAfterFailure = true
        try audit(app, screen: "sign-in")
    }
}
