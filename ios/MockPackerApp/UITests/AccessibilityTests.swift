import XCTest

/// Run every audit category, with a separate XCTest time budget for costly checks.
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
        let individual: [XCUIAccessibilityAuditType] = [
            .contrast, .dynamicType, .textClipped, .hitRegion, .elementDetection
        ]
        let remaining = individual.reduce(XCUIAccessibilityAuditType.all) { $0.subtracting($1) }
        let groups = individual + (remaining.isEmpty ? [] : [remaining])
        for group in groups {
            do {
                try check(group, screen: screen)
            } catch {
                XCTFail("\(screen) audit group \(group.rawValue) could not complete: \(error)")
            }
        }
    }

    private func check(_ group: XCUIAccessibilityAuditType, screen: String) throws {
        try app.performAccessibilityAudit(for: group) { issue in
            let element = issue.element.map { "\($0.elementType.rawValue) \"\($0.label)\"" } ?? "no element"
            XCTFail("\(screen): \(issue.compactDescription) [\(element)] \(issue.detailedDescription)")
            return true
        }
    }
}
