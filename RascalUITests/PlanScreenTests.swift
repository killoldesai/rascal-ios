import XCTest

/// The Plan screen's 1.1 changes: budget meter, one-time hint, "Up next" and "Kept" markers, swap Undo.
final class PlanScreenTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func openPlan(_ app: XCUIApplication) {
        app.launch()
        XCTAssertTrue(app.buttons["welcome.go"].waitForExistence(timeout: 15))
        app.buttons["welcome.go"].tap()
        XCTAssertTrue(app.staticTexts["household.title"].waitForExistence(timeout: 10))
        app.buttons["household.next"].tap()
        XCTAssertTrue(app.staticTexts["rules.title"].waitForExistence(timeout: 10))
        var tries = 0
        while !(app.buttons["rules.plan"].exists && app.buttons["rules.plan"].isHittable) && tries < 8 {
            app.swipeUp()
            tries += 1
        }
        app.buttons["rules.plan"].tap()
        XCTAssertTrue(app.staticTexts["plan.title"].waitForExistence(timeout: 20))
    }

    @MainActor
    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id]
    }

    @MainActor
    func testMeterHintMarkersAndUndo() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-state", "-stub-premium"]      // no -still, so the hint shows
        openPlan(app)

        // The budget meter reads as one sentence and mentions the budget.
        let meter = element(app, "plan.meter")
        XCTAssertTrue(meter.waitForExistence(timeout: 10))
        XCTAssertTrue(meter.label.contains("budget"), "meter label was: \(meter.label)")
        XCTAssertTrue(meter.label.hasPrefix("Dinners cost"))

        // The one-time hint is there and goes away for good.
        XCTAssertTrue(element(app, "plan.hint").waitForExistence(timeout: 5))
        app.buttons["plan.hint.dismiss"].tap()
        XCTAssertFalse(element(app, "plan.hint").waitForExistence(timeout: 2))

        // The first uncooked dinner is "Up next".
        XCTAssertEqual(app.buttons["plan.open.0"].value as? String, "Up next")
        XCTAssertNotEqual(app.buttons["plan.open.1"].value as? String, "Up next")

        // Locking a dinner is visible in its control.
        let lock = app.buttons["plan.lock.2"]
        XCTAssertTrue(lock.label.hasPrefix("Lock"))
        lock.tap()
        XCTAssertTrue(lock.label.hasPrefix("Unlock"))
        lock.tap()
        XCTAssertTrue(lock.label.hasPrefix("Lock"))

        // Swap the second dinner, see the toast, undo, and get the original back.
        let before = app.buttons["plan.open.1"].label
        app.buttons["plan.swap.1"].tap()
        XCTAssertTrue(app.buttons["swap.option.0"].waitForExistence(timeout: 10))
        app.buttons["swap.option.0"].tap()
        XCTAssertTrue(element(app, "plan.toast").waitForExistence(timeout: 5))
        XCTAssertNotEqual(app.buttons["plan.open.1"].label, before)
        app.buttons["plan.undo"].tap()
        XCTAssertFalse(element(app, "plan.toast").waitForExistence(timeout: 2))
        XCTAssertEqual(app.buttons["plan.open.1"].label, before)
    }

    @MainActor
    func testToastGoesAwayOnItsOwn() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-state", "-stub-premium", "-still"]
        openPlan(app)
        app.buttons["plan.swap.1"].tap()
        XCTAssertTrue(app.buttons["swap.option.0"].waitForExistence(timeout: 10))
        app.buttons["swap.option.0"].tap()
        let toast = element(app, "plan.toast")
        XCTAssertTrue(toast.waitForExistence(timeout: 5))
        // Gone after about five seconds.
        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: toast)
        waitForExpectations(timeout: 10)
        // With -still there is no hint either.
        XCTAssertFalse(element(app, "plan.hint").exists)
    }

    @MainActor
    func testReshuffleClearsTheToast() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-state", "-stub-premium", "-still"]
        openPlan(app)
        app.buttons["plan.swap.1"].tap()
        XCTAssertTrue(app.buttons["swap.option.0"].waitForExistence(timeout: 10))
        app.buttons["swap.option.0"].tap()
        XCTAssertTrue(element(app, "plan.toast").waitForExistence(timeout: 5))
        app.buttons["plan.reshuffle"].tap()
        XCTAssertFalse(element(app, "plan.toast").waitForExistence(timeout: 2))
    }
}
