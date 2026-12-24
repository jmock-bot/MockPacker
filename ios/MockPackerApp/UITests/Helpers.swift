import XCTest

extension XCUIApplication {
    @MainActor
    func signIn() {
        let email = textFields["Email"]
        XCTAssertTrue(email.waitForExistence(timeout: 30))
        email.tap()
        email.typeText("sample@example.com")
        let password = secureTextFields["Password"]
        password.tap()
        password.typeText("not-a-real-password\n")
        XCTAssertTrue(tabBars.buttons["Home"].waitForExistence(timeout: 10))
    }
}

extension XCTestCase {
    @MainActor
    func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIApplication().screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Reports every issue with the element it is about.
    @MainActor
    func audit(_ app: XCUIApplication, screen: String) throws {
        try app.performAccessibilityAudit { issue in
            let element = issue.element.map { "\($0.elementType.rawValue) \"\($0.label)\"" } ?? "no element"
            XCTFail("\(screen): \(issue.compactDescription) [\(element)] \(issue.detailedDescription)")
            return true
        }
    }
}
