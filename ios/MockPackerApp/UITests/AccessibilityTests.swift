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
        try audit(screen: tab)
    }

    private func landmarkElement(_ landmark: String) -> XCUIElement {
        let text = app.staticTexts[landmark]
        if text.waitForExistence(timeout: 2) { return text }
        let button = app.buttons[landmark]
        if button.waitForExistence(timeout: 8) { return button }
        return text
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
                try run(group, screen: screen)
            } catch {
                // One retry: Intel and busy simulators sometimes miss the audit deadline.
                do {
                    reselectTabIfNeeded(screen)
                    try run(group, screen: screen)
                } catch {
                    XCTFail("\(screen) audit group \(group.rawValue) could not complete: \(error)")
                }
            }
        }
    }

    /// The Dynamic Type audit can rebuild TabView and leave another tab on screen.
    private func reselectTabIfNeeded(_ screen: String) {
        let landmarks = [
            "Home": "Trip Readiness",
            "Trips": "Join a trip with a code",
            "Packing": "Add item",
            "Group": "Start something",
        ]
        guard let landmark = landmarks[screen] else { return }
        scrollToTop()
        let button = app.tabBars.buttons[screen]
        if button.waitForExistence(timeout: 2) {
            button.tap()
        }
        let label = landmarkElement(landmark)
        _ = label.waitForExistence(timeout: 5)
        if label.exists, !label.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(label.isHittable, "\(screen) landmark “\(landmark)” is not visible before the audit")
    }

    private func run(_ group: XCUIAccessibilityAuditType, screen: String) throws {
        if group == .contrast {
            try auditContrastAcrossScroll(screen: screen)
        } else {
            try check(group, screen: screen, visibleContrastOnly: false)
        }
    }

    /// Contrast sampling fails for labels that are still below the fold, so check each viewport.
    private func auditContrastAcrossScroll(screen: String) throws {
        scrollToTop()
        for _ in 0..<6 {
            try check(.contrast, screen: screen, visibleContrastOnly: true)
            app.swipeUp()
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        }
        try check(.contrast, screen: screen, visibleContrastOnly: true)
        scrollToTop()
    }

    private func scrollToTop() {
        for _ in 0..<4 {
            app.swipeDown()
        }
    }

    private func check(
        _ group: XCUIAccessibilityAuditType,
        screen: String,
        visibleContrastOnly: Bool
    ) throws {
        try app.performAccessibilityAudit(for: group) { issue in
            if visibleContrastOnly, let element = issue.element, !self.isFullyVisible(element) {
                return true
            }
            let element = issue.element.map { "\($0.elementType.rawValue) \"\($0.label)\"" } ?? "no element"
            XCTFail("\(screen): \(issue.compactDescription) [\(element)] \(issue.detailedDescription)")
            return true
        }
    }

    /// Labels under the floating tab bar or still below the fold are not contrast-sampled yet.
    private func isFullyVisible(_ element: XCUIElement) -> Bool {
        guard element.exists else { return false }
        let frame = element.frame
        guard frame.width > 1, frame.height > 1 else { return false }
        let window = app.windows.firstMatch.frame
        let tabBar = app.tabBars.firstMatch
        let visibleBottom = tabBar.exists ? tabBar.frame.minY : window.maxY
        let visibleTop = window.minY + 44
        return frame.minY >= visibleTop
            && frame.maxY <= visibleBottom
            && frame.minX >= window.minX
            && frame.maxX <= window.maxX
    }
}
