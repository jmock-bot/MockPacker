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

    func testHome() throws {
        try auditSignedInTab("Home")
    }

    func testTrips() throws {
        try auditSignedInTab("Trips")
    }

    func testPacking() throws {
        try auditSignedInTab("Packing")
    }

    func testGroup() throws {
        try auditSignedInTab("Group")
    }

    private func auditSignedInTab(_ tab: String) throws {
        app.launch()
        app.signIn()
        let button = app.tabBars.buttons[tab]
        XCTAssertTrue(button.waitForExistence(timeout: 10), "\(tab) tab is missing")
        button.tap()
        let landmarks = [
            "Home": "Trip Readiness",
            "Trips": "Join a trip with a code",
            "Packing": "Add item",
            "Group": "Start something",
        ]
        if let landmark = landmarks[tab] {
            let label = landmarkElement(landmark)
            XCTAssertTrue(
                label.waitForExistence(timeout: 10),
                "\(tab) did not show “\(landmark)”"
            )
            if !label.isHittable {
                app.swipeUp()
            }
            XCTAssertTrue(label.isHittable, "\(tab) landmark “\(landmark)” is not visible")
        }
        if tab != "Home" {
            XCTAssertFalse(
                app.staticTexts["Trip Readiness"].isHittable,
                "\(tab) is still showing the Home screen"
            )
        }
        revealAuditTargets(tab)
        try audit(screen: tab)
    }

    private func landmarkElement(_ landmark: String) -> XCUIElement {
        let text = app.staticTexts[landmark]
        if text.waitForExistence(timeout: 10) { return text }
        return app.buttons[landmark]
    }

    /// Reports every issue with the element it is about.
    private func audit(screen: String) throws {
        let individual: [XCUIAccessibilityAuditType] = [
            .contrast, .dynamicType, .textClipped, .hitRegion, .elementDetection
        ]
        let remaining = individual.reduce(XCUIAccessibilityAuditType.all) { $0.subtracting($1) }
        let groups = individual + (remaining.isEmpty ? [] : [remaining])
        for group in groups {
            reselectTabIfNeeded(screen)
            do {
                try check(group, screen: screen)
            } catch {
                // One retry: Intel and busy simulators sometimes miss the audit deadline.
                do {
                    reselectTabIfNeeded(screen)
                    try check(group, screen: screen)
                } catch {
                    XCTFail("\(screen) audit group \(group.rawValue) could not complete: \(error)")
                }
            }
        }
    }

    /// The Dynamic Type audit can rebuild TabView and leave Home on screen.
    private func reselectTabIfNeeded(_ screen: String) {
        guard ["Home", "Trips", "Packing", "Group"].contains(screen) else { return }
        let button = app.tabBars.buttons[screen]
        if button.waitForExistence(timeout: 2) {
            button.tap()
        }
        revealAuditTargets(screen)
    }

    /// Bring lower labels fully above the tab bar so contrast sampling sees them.
    private func revealAuditTargets(_ screen: String) {
        let targets = [
            "Home": "Try it",
            "Packing": "ID card",
            "Trips": "Join a trip with a code",
        ]
        guard let name = targets[screen] else { return }
        let element = landmarkElement(name)
        var attempts = 0
        while element.waitForExistence(timeout: 2), !element.isHittable, attempts < 4 {
            app.swipeUp()
            attempts += 1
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
