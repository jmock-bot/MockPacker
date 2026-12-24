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
        signIn()
        for tab in ["Trips", "Packing", "Days", "Group", "Home"] {
            app.tabBars.buttons[tab].tap()
            XCTAssertTrue(app.staticTexts["\(tab) isn’t ready yet"].waitForExistence(timeout: 5))
        }
        capture("home")
        app.buttons["Account"].tap()
        app.buttons["Sign out"].tap()
        XCTAssertTrue(app.buttons["Sign in"].waitForExistence(timeout: 5))
    }

    func testAnInvitationSurvivesSignIn() throws {
        app.open(try XCTUnwrap(URL(string: "mockpacker-dev://join/0123456789abcdef0123456789abcdef")))
        XCTAssertTrue(app.staticTexts["Sign in to open your trip invitation."].waitForExistence(timeout: 30))
        signIn()
        XCTAssertTrue(app.alerts["You have a trip invitation"].waitForExistence(timeout: 5))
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
        try audit("sign-in")
        signIn()
        try audit("home")
    }

    /// Reports every issue with the element it is about.
    private func audit(_ screen: String) throws {
        try app.performAccessibilityAudit { issue in
            let element = issue.element.map { "\($0.elementType.rawValue) \"\($0.label)\"" } ?? "no element"
            XCTFail("\(screen): \(issue.compactDescription) [\(element)] \(issue.detailedDescription)")
            return true
        }
    }

    private func signIn() {
        let email = app.textFields["Email"]
        XCTAssertTrue(email.waitForExistence(timeout: 30))
        email.tap()
        email.typeText("sample@example.com")
        let password = app.secureTextFields["Password"]
        password.tap()
        password.typeText("not-a-real-password\n")
        XCTAssertTrue(app.tabBars.buttons["Home"].waitForExistence(timeout: 10))
    }

    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
