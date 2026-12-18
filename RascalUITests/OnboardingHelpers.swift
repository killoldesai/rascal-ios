import XCTest

extension XCTestCase {
    /// Walks the first-run questions and taps "Plan my week". Defaults: "None" for allergies, nothing else changed.
    /// Stops right after that tap, so a test can check what happens next (a paywall, the beat, the plan).
    @MainActor
    func answerOnboarding(_ app: XCUIApplication, allergies: [String] = [], dislikes: [String] = [], equipment: [String] = []) {
        XCTAssertTrue(app.buttons["welcome.go"].waitForExistence(timeout: 15))
        app.buttons["welcome.go"].tap()
        XCTAssertTrue(app.staticTexts["onb.budget.title"].waitForExistence(timeout: 15))
        app.buttons["onb.next"].tap()
        XCTAssertTrue(app.staticTexts["onb.table.title"].waitForExistence(timeout: 10))
        app.buttons["onb.next"].tap()
        XCTAssertTrue(app.staticTexts["onb.diet.title"].waitForExistence(timeout: 10))
        app.buttons["onb.next"].tap()
        XCTAssertTrue(app.staticTexts["onb.allergy.title"].waitForExistence(timeout: 10))
        if allergies.isEmpty {
            app.buttons["onb.allergy.none"].tap()
        } else {
            for a in allergies { reveal(app.buttons["onb.allergy.\(a)"], in: app); app.buttons["onb.allergy.\(a)"].tap() }
        }
        app.buttons["onb.next"].tap()
        XCTAssertTrue(app.staticTexts["onb.extras.title"].waitForExistence(timeout: 10))
        for d in dislikes { reveal(app.buttons["onb.dislike.\(d)"], in: app); app.buttons["onb.dislike.\(d)"].tap() }
        for e in equipment { reveal(app.buttons["onb.equip.\(e)"], in: app); app.buttons["onb.equip.\(e)"].tap() }
        app.buttons["onb.next"].tap()
    }

    /// `answerOnboarding`, then wait for the plan.
    @MainActor
    func finishOnboarding(_ app: XCUIApplication, allergies: [String] = [], dislikes: [String] = [], equipment: [String] = []) {
        answerOnboarding(app, allergies: allergies, dislikes: dislikes, equipment: equipment)
        XCTAssertTrue(app.staticTexts["plan.title"].waitForExistence(timeout: 20))
    }

    @MainActor
    func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        var tries = 0
        while !(element.exists && element.isHittable) && tries < 8 {
            app.swipeUp()
            tries += 1
        }
    }
}
