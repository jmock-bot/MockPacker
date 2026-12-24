import XCTest

/// Apple's accessibility audit of every screen. It times out on GitHub's Intel Macs, so
/// CI runs this class in its own job on Apple silicon.
@MainActor
final class AccessibilityTests: XCTestCase {
    private let app = XCUIApplication()

    func testSignIn() throws {
        app.launch()
        XCTAssertTrue(app.buttons["Sign in"].waitForExistence(timeout: 30))
        try audit(screen: "sign-in")
    }

    func testTripScreens() throws {
        app.launch()
        app.signIn()
        for tab in ["Home", "Trips", "Packing", "Group"] {
            app.tabBars.buttons[tab].tap()
            try audit(screen: tab)
        }
    }

    /// Reports every issue with the element it is about.
    private func audit(screen: String) throws {
        try app.performAccessibilityAudit { issue in
            let element = issue.element.map { "\($0.elementType.rawValue) \"\($0.label)\"" } ?? "no element"
            XCTFail("\(screen): \(issue.compactDescription) [\(element)] \(issue.detailedDescription)")
            return true
        }
    }
}
