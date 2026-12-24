import XCTest

extension XCUIApplication {
    @MainActor
    func signIn(expectHome: Bool = true) {
        let email = textFields["Email"]
        XCTAssertTrue(email.waitForExistence(timeout: 30))
        email.tap()
        email.typeText("sample@example.com")
        let password = secureTextFields["Password"]
        password.tap()
        password.typeText("not-a-real-password")
        let submit = buttons["Sign in"]
        XCTAssertTrue(submit.waitForExistence(timeout: 10))
        submit.tap()
        if expectHome {
            XCTAssertTrue(tabBars.buttons["Home"].waitForExistence(timeout: 10))
        } else {
            XCTAssertTrue(email.waitForNonExistence(timeout: 30),
                          "Sign-in screen did not dismiss")
        }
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
}
