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
        app.launchArguments = ["-reset-state", "-stub-premium", "-still"]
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
        scrollTo(app.buttons["rules.equip.air_fryer"], in: app)
        app.buttons["rules.equip.air_fryer"].tap()
        snap("02b-rules")
        scrollTo(app.buttons["rules.plan"], in: app)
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

        // cook the first dinner: recipe -> cook mode -> every step -> "I cooked it!" -> home
        app.buttons["plan.open.0"].tap()
        XCTAssertTrue(app.buttons["recipe.cook"].waitForExistence(timeout: 10))
        app.buttons["recipe.cook"].tap()
        XCTAssertTrue(app.staticTexts["cook.step"].waitForExistence(timeout: 10))
        snap("13-cook")
        var guardCount = 0
        while !app.buttons["cook.done"].exists && guardCount < 30 {
            app.buttons["cook.next"].tap()
            guardCount += 1
        }
        XCTAssertTrue(app.buttons["cook.done"].waitForExistence(timeout: 5))
        snap("14-cook-last-step")
        app.buttons["cook.done"].tap()
        XCTAssertTrue(app.staticTexts["stash.title"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["stash.progress"].label.hasPrefix("1 of"))
        snap("15-stash")

        // the kitchen shelf: tick what you already own and it comes off the bill
        scrollTo(app.buttons["stash.pantry"], in: app)
        app.buttons["stash.pantry"].tap()
        XCTAssertTrue(app.staticTexts["pantry.title"].waitForExistence(timeout: 10))
        snap("16-pantry")
        // tick two things the sample week uses, found with the search box, so the savings show
        let search = app.textFields["pantry.search"]
        scrollTo(search, in: app)
        for word in ["garlic", "yellow onion"] {
            search.tap()
            search.typeText(word)
            let item = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'pantry.item.' AND value == 'not owned'")).firstMatch
            XCTAssertTrue(item.waitForExistence(timeout: 5))
            item.tap()
            search.tap()
            search.press(forDuration: 1.0)
            app.menuItems["Select All"].firstMatch.tap()
            search.typeText(XCUIKeyboardKey.delete.rawValue)
        }
        XCTAssertTrue(app.staticTexts["pantry.count"].label.hasPrefix("2 items"))
        let done = app.keyboards.buttons.matching(NSPredicate(format: "label ==[c] 'done' OR label ==[c] 'return'")).firstMatch
        if done.exists { done.tap() }                                // close the keyboard for the picture
        app.swipeDown()
        snap("17-pantry-ticked")

        // Me and settings
        app.buttons["pantry.back"].tap()
        XCTAssertTrue(app.staticTexts["stash.title"].waitForExistence(timeout: 10))
        scrollTo(app.buttons["stash.me"], in: app)
        app.buttons["stash.me"].tap()
        XCTAssertTrue(app.staticTexts["me.title"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["me.row.household"].exists)
        snap("19-me")
        let calm = app.switches["me.calm"]
        scrollTo(calm, in: app)
        calm.tap()
        XCTAssertEqual(calm.value as? String, "1")
        snap("20-me-calm")
    }

    /// Soft paywall: the whole first week is free (every recipe, the grocery list). Finishing it and asking for
    /// the next week shows the paywall; a (stubbed) purchase unlocks planning.
    @MainActor
    func testPaywallGates() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-state", "-stub-store", "-stub-cooked-all", "-still"]
        app.launch()
        XCTAssertTrue(app.buttons["welcome.go"].waitForExistence(timeout: 15))
        app.buttons["welcome.go"].tap()
        XCTAssertTrue(app.staticTexts["household.title"].waitForExistence(timeout: 15))
        scrollTo(app.buttons["household.next"], in: app)
        app.buttons["household.next"].tap()
        XCTAssertTrue(app.staticTexts["rules.title"].waitForExistence(timeout: 10))
        scrollTo(app.buttons["rules.plan"], in: app)
        app.buttons["rules.plan"].tap()
        XCTAssertTrue(app.staticTexts["plan.title"].waitForExistence(timeout: 20))

        // Week 1 is free: a second recipe and the grocery list open without a paywall.
        app.buttons["plan.open.0"].tap()
        XCTAssertTrue(app.staticTexts["recipe.title"].waitForExistence(timeout: 10))
        app.buttons["recipe.back"].tap()
        XCTAssertTrue(app.staticTexts["plan.title"].waitForExistence(timeout: 10))
        app.buttons["plan.open.1"].tap()
        XCTAssertTrue(app.staticTexts["recipe.title"].waitForExistence(timeout: 10))
        app.buttons["recipe.back"].tap()
        XCTAssertTrue(app.staticTexts["plan.title"].waitForExistence(timeout: 10))
        app.buttons["plan.grocery"].tap()
        XCTAssertTrue(app.staticTexts["grocery.title"].waitForExistence(timeout: 10))
        app.buttons["Back"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["plan.title"].waitForExistence(timeout: 10))

        // Finish the week (-stub-cooked-all) and ask for the next one.
        app.buttons["Back"].firstMatch.tap()                       // plan -> home
        XCTAssertTrue(app.staticTexts["stash.title"].waitForExistence(timeout: 10))
        scrollTo(app.buttons["stash.weekdone"], in: app)
        app.buttons["stash.weekdone"].tap()
        XCTAssertTrue(app.staticTexts["week.title"].waitForExistence(timeout: 10))
        app.buttons["week.next"].tap()
        XCTAssertTrue(app.staticTexts["paywall.title"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["paywall.start"].exists)
        XCTAssertTrue(app.staticTexts["paywall.subline"].exists)
        XCTAssertTrue(app.buttons["paywall.offer.annual"].label.contains("save 63 percent"),
                      "annual label was: \(app.buttons["paywall.offer.annual"].label)")
        XCTAssertTrue(app.descendants(matching: .any)["paywall.timeline"].exists)
        XCTAssertEqual(app.switches["paywall.remind"].value as? String, "1")
        snap("11-paywall")
        app.buttons["paywall.howtocancel"].tap()
        XCTAssertTrue(app.staticTexts["cancel.title"].waitForExistence(timeout: 10))
        snap("12-how-to-cancel")
        app.buttons["cancel.close"].tap()                          // close the cancel sheet
        XCTAssertTrue(app.buttons["paywall.later"].waitForExistence(timeout: 10))
        // Terms and Privacy are on the paywall (scroll to them: they sit at the bottom).
        let terms = app.descendants(matching: .any)["paywall.terms"]
        let privacy = app.descendants(matching: .any)["paywall.privacy"]
        scrollTo(privacy, in: app)
        XCTAssertTrue(terms.exists, "terms link missing")
        XCTAssertTrue(privacy.exists, "privacy link missing")
        scrollToTop(app)
        app.buttons["paywall.later"].tap()
        XCTAssertTrue(app.staticTexts["week.title"].waitForExistence(timeout: 10))   // still on the finished week

        app.buttons["week.next"].tap()                             // ask again, then buy (stubbed)
        XCTAssertTrue(app.buttons["paywall.start"].waitForExistence(timeout: 10))
        app.buttons["paywall.start"].tap()
        XCTAssertTrue(app.staticTexts["paywall.title"].waitForNonExistence(timeout: 10))
        app.buttons["week.next"].tap()
        XCTAssertTrue(app.staticTexts["plan.title"].waitForExistence(timeout: 20))      // the next week is planned
    }

    /// After the free week, planning again (here: new answers on first run, as after "Start over") asks for Premium.
    @MainActor
    func testPlanningAfterTheFreeWeekAsksForPremium() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-state", "-stub-store", "-stub-free-week-done", "-still"]
        app.launch()
        XCTAssertTrue(app.buttons["welcome.go"].waitForExistence(timeout: 15))
        app.buttons["welcome.go"].tap()
        XCTAssertTrue(app.staticTexts["household.title"].waitForExistence(timeout: 15))
        scrollTo(app.buttons["household.next"], in: app)
        app.buttons["household.next"].tap()
        XCTAssertTrue(app.staticTexts["rules.title"].waitForExistence(timeout: 10))
        scrollTo(app.buttons["rules.plan"], in: app)
        app.buttons["rules.plan"].tap()
        XCTAssertTrue(app.staticTexts["paywall.title"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["plan.title"].exists)
        app.buttons["paywall.start"].tap()                         // stubbed purchase
        XCTAssertTrue(app.staticTexts["paywall.title"].waitForNonExistence(timeout: 10))
        scrollTo(app.buttons["rules.plan"], in: app)
        app.buttons["rules.plan"].tap()
        XCTAssertTrue(app.staticTexts["plan.title"].waitForExistence(timeout: 20))
    }

    /// The end of the week: "how the week went", then a receipt (a sample one, as CI has no camera or photos)
    /// compared with the plan, and the Stash it adds to.
    @MainActor
    func testReceiptAndWeekComplete() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-state", "-stub-premium", "-stub-receipt", "-stub-cooked-all", "-still"]
        app.launch()
        XCTAssertTrue(app.buttons["welcome.go"].waitForExistence(timeout: 15))
        app.buttons["welcome.go"].tap()
        XCTAssertTrue(app.staticTexts["household.title"].waitForExistence(timeout: 15))
        scrollTo(app.buttons["household.next"], in: app)
        app.buttons["household.next"].tap()
        XCTAssertTrue(app.staticTexts["rules.title"].waitForExistence(timeout: 10))
        scrollTo(app.buttons["rules.plan"], in: app)
        app.buttons["rules.plan"].tap()
        XCTAssertTrue(app.staticTexts["plan.title"].waitForExistence(timeout: 20))
        app.buttons["Back"].firstMatch.tap()                      // plan -> home
        XCTAssertTrue(app.staticTexts["stash.title"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["stash.alldone"].waitForExistence(timeout: 5))

        scrollTo(app.buttons["stash.weekdone"], in: app)
        app.buttons["stash.weekdone"].tap()
        XCTAssertTrue(app.staticTexts["week.title"].waitForExistence(timeout: 10))
        snap("21-week-complete")

        app.buttons["week.receipt"].tap()
        XCTAssertTrue(app.staticTexts["receipt.title"].waitForExistence(timeout: 10))
        snap("22-receipt")
        scrollTo(app.buttons["receipt.sample"], in: app)
        app.buttons["receipt.sample"].tap()
        XCTAssertTrue(app.staticTexts["reveal.title"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["reveal.actual"].label.contains("46.33"))
        XCTAssertTrue(app.staticTexts["reveal.verdict"].label.contains("stashed"))
        snap("23-receipt-reveal")

        app.buttons["reveal.done"].tap()
        XCTAssertTrue(app.staticTexts["stash.title"].waitForExistence(timeout: 10))
        scrollTo(app.staticTexts["stash.stashtotal"], in: app)
        XCTAssertTrue(app.staticTexts["stash.stashtotal"].exists)
        snap("24-stash-with-savings")
    }

    /// Rascal really moves: his frame number changes while the Welcome screen is open.
    @MainActor
    func testZRascalAnimates() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-state", "-anim-probe"]
        app.launch()
        let anim = app.descendants(matching: .any)["rascal.anim"]
        XCTAssertTrue(anim.waitForExistence(timeout: 15))
        var seen = Set<String>()
        for _ in 0..<6 {                                   // sample over ~3 seconds
            seen.insert(anim.value as? String ?? "")
            Thread.sleep(forTimeInterval: 0.5)
        }
        let note = XCTAttachment(string: "frames seen: \(seen.sorted())")
        note.lifetime = .keepAlways
        add(note)
        XCTAssertGreaterThan(seen.count, 2, "Rascal should show several different frames in 3 seconds, saw \(seen.sorted())")
        snap("18-rascal-moving")
    }

    /// The week and a lock come back after the app is closed and reopened. Named to run last: it leaves the app running.
    @MainActor
    func testYourWeekSurvivesRelaunch() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-state", "-still"]
        app.launch()
        XCTAssertTrue(app.buttons["welcome.go"].waitForExistence(timeout: 15))
        app.buttons["welcome.go"].tap()
        XCTAssertTrue(app.staticTexts["household.title"].waitForExistence(timeout: 15))
        scrollTo(app.buttons["household.next"], in: app)
        app.buttons["household.next"].tap()
        XCTAssertTrue(app.staticTexts["rules.title"].waitForExistence(timeout: 10))
        scrollTo(app.buttons["rules.plan"], in: app)
        app.buttons["rules.plan"].tap()
        XCTAssertTrue(app.staticTexts["plan.title"].waitForExistence(timeout: 20))

        let firstTitle = app.buttons["plan.open.0"].label
        let lock = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Lock '")).firstMatch
        XCTAssertTrue(lock.waitForExistence(timeout: 5))
        lock.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Unlock '")).firstMatch.waitForExistence(timeout: 5))

        app.terminate()
        let again = XCUIApplication()                       // no reset flag: the saved week should load
        again.launchArguments = ["-still"]
        again.launch()
        XCTAssertTrue(again.staticTexts["stash.title"].waitForExistence(timeout: 20),
                      "reopening should land on home with the saved week, not the welcome screen")
        again.buttons["stash.week"].tap()
        XCTAssertTrue(again.staticTexts["plan.title"].waitForExistence(timeout: 10))
        XCTAssertEqual(again.buttons["plan.open.0"].label, firstTitle)
        XCTAssertTrue(again.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Unlock '")).firstMatch.exists)
    }

    /// Swipes up until the element is on screen (long screens scroll; lazy grids only build what is visible).
    @MainActor
    private func scrollToTop(_ app: XCUIApplication) {
        for _ in 0..<4 { app.swipeDown() }
    }

    @MainActor
    private func scrollTo(_ element: XCUIElement, in app: XCUIApplication) {
        var tries = 0
        while !(element.exists && element.isHittable) && tries < 8 {
            app.swipeUp()
            tries += 1
        }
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
