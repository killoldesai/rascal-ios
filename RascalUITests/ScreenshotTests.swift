import XCTest

/// Launches the app in the Simulator, walks the first flow and saves a PNG of each screen.
/// CI passes TEST_RUNNER_SCREENSHOT_DIR, which reaches this process as
/// SCREENSHOT_DIR; the workflow uploads that folder as a build artifact.
final class ScreenshotTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testWelcomeToPlan() throws {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.staticTexts["welcome.title"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["welcome.go"].exists)
        snap("01-welcome")

        app.buttons["welcome.go"].tap()
        XCTAssertTrue(app.staticTexts["household.title"].waitForExistence(timeout: 10))
        snap("02-household")

        app.buttons["household.next"].tap()
        XCTAssertTrue(app.staticTexts["rules.title"].waitForExistence(timeout: 10))
        app.buttons["rules.allergy.peanut"].tap()
        app.buttons["rules.dislike.mushroom"].tap()
        app.buttons["rules.equip.air_fryer"].tap()
        snap("02b-rules")
        app.buttons["rules.plan"].tap()
        XCTAssertTrue(app.staticTexts["plan.title"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.staticTexts["plan.cost"].exists)
        XCTAssertTrue(app.otherElements["plan.meal.0"].waitForExistence(timeout: 5)
                      || app.staticTexts["plan.meal.0"].exists)
        snap("03-plan")

        app.buttons["plan.reshuffle"].tap()
        XCTAssertTrue(app.staticTexts["plan.cost"].waitForExistence(timeout: 20))
        snap("04-plan-reshuffled")

        app.buttons["plan.grocery"].tap()
        XCTAssertTrue(app.staticTexts["grocery.title"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["grocery.total"].exists)
        snap("05-grocery")

        // tick the first item off
        let firstCheck = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'grocery.check.'")).firstMatch
        XCTAssertTrue(firstCheck.waitForExistence(timeout: 5))
        firstCheck.tap()
        XCTAssertTrue(app.staticTexts["1 of"].exists || app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '1 of'")).firstMatch.exists)
        snap("06-grocery-checked")

        // back to the plan, open the first dinner
        app.buttons["Back"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["plan.title"].waitForExistence(timeout: 10))
        app.buttons["plan.open.0"].tap()
        XCTAssertTrue(app.staticTexts["recipe.title"].waitForExistence(timeout: 10))
        snap("07-recipe")
        app.swipeUp()
        snap("08-recipe-steps")

        // back to the plan, swap the second dinner
        app.buttons["recipe.back"].tap()
        XCTAssertTrue(app.staticTexts["plan.title"].waitForExistence(timeout: 10))
        app.buttons["plan.swap.1"].tap()
        XCTAssertTrue(app.staticTexts["swap.title"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["swap.option.0"].waitForExistence(timeout: 10))
        snap("09-swap")
        app.buttons["swap.option.0"].tap()
        XCTAssertTrue(app.staticTexts["plan.title"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["plan.cost"].waitForExistence(timeout: 10))
        snap("10-plan-after-swap")
    }

    @MainActor
    private func snap(_ name: String) {
        let shot = XCUIScreen.main.screenshot()

        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)

        guard let dir = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"], !dir.isEmpty else { return }
        let folder = URL(fileURLWithPath: dir, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? shot.pngRepresentation.write(to: folder.appendingPathComponent("\(name).png"))
    }
}
