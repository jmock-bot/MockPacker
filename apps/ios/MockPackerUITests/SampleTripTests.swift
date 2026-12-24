import XCTest

@MainActor
final class SampleTripTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testPackingAnItemUpdatesReadiness() {
        app.launch()
        XCTAssertTrue(app.staticTexts["Trip readiness"].waitForExistence(timeout: 30))
        let mine = app.descendants(matching: .any)["You"]
        reveal(mine)
        XCTAssertEqual(mine.value as? String, "5 of 8")

        app.tabBars.buttons["Packing"].tap()
        XCTAssertTrue(app.staticTexts["9 of 20 packed"].waitForExistence(timeout: 5))
        app.buttons["To pack"].tap()
        let item = app.descendants(matching: .any)["White linen outfit"]
        reveal(item)
        item.tap()
        XCTAssertTrue(app.staticTexts["10 of 20 packed"].waitForExistence(timeout: 5))
        XCTAssertFalse(item.exists, "A packed item leaves the To pack list")

        app.tabBars.buttons["Home"].tap()
        XCTAssertEqual(mine.value as? String, "6 of 8")
    }

    func testScreens() {
        for style in [XCUIDevice.Appearance.light, .dark] {
            XCUIDevice.shared.appearance = style
            let mode = style == .light ? "light" : "dark"
            app.launch()
            XCTAssertTrue(app.staticTexts["Trip readiness"].waitForExistence(timeout: 30))
            capture("home-\(mode)")
            app.tabBars.buttons["Packing"].tap()
            capture("packing-\(mode)")
            app.tabBars.buttons["Days"].tap()
            capture("days-\(mode)")
            app.staticTexts["Formal dinner"].firstMatch.exists
                ? app.staticTexts["Formal dinner"].firstMatch.tap()
                : app.cells.element(boundBy: 3).tap()
            XCTAssertTrue(app.staticTexts["Formal evening"].waitForExistence(timeout: 5))
            capture("day-\(mode)")
        }
        XCUIDevice.shared.appearance = .light
    }

    func testAccessibility() throws {
        app.launch()
        for tab in ["Home", "Packing", "Days"] {
            app.tabBars.buttons[tab].tap()
            try app.performAccessibilityAudit()
        }
    }

    private func reveal(_ element: XCUIElement) {
        for _ in 0..<8 where !(element.exists && element.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(element.exists)
    }

    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
