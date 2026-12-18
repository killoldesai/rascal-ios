import XCTest

/// The 1.1 first-run flow: one question per screen, answers carried forward, a beat, then the plan.
final class OnboardingTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func label(_ app: XCUIApplication, _ id: String) -> String {
        app.staticTexts[id].label
    }

    /// Presets change the budget, Back keeps answers, Back from the first question returns to the welcome screen.
    @MainActor
    func testBudgetPresetBackAndProgress() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-state", "-stub-premium", "-still"]
        app.launch()
        XCTAssertTrue(app.buttons["welcome.go"].waitForExistence(timeout: 15))
        app.buttons["welcome.go"].tap()
        XCTAssertTrue(app.staticTexts["onb.budget.title"].waitForExistence(timeout: 10))
        XCTAssertEqual(label(app, "onb.budget.value"), "$70")
        app.buttons["onb.budget.preset.100"].tap()
        XCTAssertEqual(label(app, "onb.budget.value"), "$100")
        XCTAssertTrue(app.descendants(matching: .any)["onb.progress"].label.hasPrefix("Step 1 of 5"))

        app.buttons["onb.next"].tap()
        XCTAssertTrue(app.staticTexts["onb.table.title"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["onb.progress"].label.hasPrefix("Step 2 of 5"))
        XCTAssertEqual(label(app, "onb.adults"), "2")
        XCTAssertEqual(label(app, "onb.kids"), "0")

        app.buttons["onb.back"].tap()
        XCTAssertTrue(app.staticTexts["onb.budget.title"].waitForExistence(timeout: 10))
        XCTAssertEqual(label(app, "onb.budget.value"), "$100")      // the answer survived going back

        app.buttons["onb.back"].tap()
        XCTAssertTrue(app.buttons["welcome.go"].waitForExistence(timeout: 10))
    }

    /// The allergy screen needs an answer; "None" counts as one, and picking an allergy clears "None".
    @MainActor
    func testAllergyScreenNeedsAnAnswer() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-state", "-stub-premium", "-still"]
        app.launch()
        XCTAssertTrue(app.buttons["welcome.go"].waitForExistence(timeout: 15))
        app.buttons["welcome.go"].tap()
        for _ in 0..<3 {
            XCTAssertTrue(app.buttons["onb.next"].waitForExistence(timeout: 10))
            app.buttons["onb.next"].tap()
        }
        XCTAssertTrue(app.staticTexts["onb.allergy.title"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["onb.next"].isEnabled)
        app.buttons["onb.allergy.none"].tap()
        XCTAssertTrue(app.buttons["onb.next"].isEnabled)
        XCTAssertEqual(app.buttons["onb.allergy.none"].value as? String, "selected")
        app.buttons["onb.allergy.milk"].tap()                       // picking one replaces "None"
        XCTAssertEqual(app.buttons["onb.allergy.none"].value as? String, "not selected")
        XCTAssertTrue(app.buttons["onb.next"].isEnabled)
        app.buttons["onb.allergy.milk"].tap()                       // and un-picking it leaves nothing answered
        XCTAssertFalse(app.buttons["onb.next"].isEnabled)
    }

    /// The beat shows (animations on), then the plan appears with the budget from the first question.
    @MainActor
    func testBeatThenPlanUsesTheBudgetAnswer() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-state", "-stub-premium"]
        app.launch()
        XCTAssertTrue(app.buttons["welcome.go"].waitForExistence(timeout: 15))
        app.buttons["welcome.go"].tap()
        XCTAssertTrue(app.staticTexts["onb.budget.title"].waitForExistence(timeout: 10))
        app.buttons["onb.budget.preset.40"].tap()
        app.buttons["onb.next"].tap()
        app.buttons["onb.next"].tap()
        app.buttons["onb.next"].tap()
        XCTAssertTrue(app.buttons["onb.allergy.none"].waitForExistence(timeout: 10))
        app.buttons["onb.allergy.none"].tap()
        app.buttons["onb.next"].tap()
        XCTAssertTrue(app.staticTexts["onb.extras.title"].waitForExistence(timeout: 10))
        app.buttons["onb.skip"].tap()                               // "Skip" on the last screen plans with the defaults
        XCTAssertTrue(app.staticTexts["onb.beat"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["plan.title"].waitForExistence(timeout: 20))
        let meter = app.descendants(matching: .any)["plan.meter"]
        XCTAssertTrue(meter.waitForExistence(timeout: 10))
        XCTAssertTrue(meter.label.contains("$40 budget"), "meter label was: \(meter.label)")
    }
}
