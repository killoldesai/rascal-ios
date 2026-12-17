import XCTest
@testable import RascalPlanner

final class BudgetMeterTests: XCTestCase {
    func testNoBudgetMeansNoMeter() {
        XCTAssertNil(BudgetMeter(low: 20, mid: 24, high: 28, budget: nil))
        XCTAssertNil(BudgetMeter(low: 20, mid: 24, high: 28, budget: 0))
    }

    func testUnderBudget() throws {
        let m = try XCTUnwrap(BudgetMeter(low: 20, mid: 24, high: 28, budget: 70))
        XCTAssertEqual(m.state, .under)
        XCTAssertEqual(m.headline, "$42–$50 under your $70 budget")
        XCTAssertEqual(m.trackMax, 70, accuracy: 0.0001)
        XCTAssertEqual(m.budgetMark, 1, accuracy: 0.0001)
        XCTAssertEqual(m.bandStart, 20.0 / 70, accuracy: 0.0001)
        XCTAssertEqual(m.bandEnd, 28.0 / 70, accuracy: 0.0001)
        XCTAssertEqual(m.midMark, 24.0 / 70, accuracy: 0.0001)
    }

    func testRangeThatCrossesTheBudgetIsClose() throws {
        let m = try XCTUnwrap(BudgetMeter(low: 60, mid: 68, high: 76, budget: 70))
        XCTAssertEqual(m.state, .close)
        XCTAssertEqual(m.headline, "Close to your $70 budget")
        XCTAssertGreaterThan(m.trackMax, 70)       // room to draw the part past the budget
        XCTAssertLessThan(m.budgetMark, 1)
    }

    func testMidAboveBudgetIsOver_matchesPlannerRule() throws {
        let m = try XCTUnwrap(BudgetMeter(low: 70, mid: 78.4, high: 90, budget: 70))
        XCTAssertEqual(m.state, .over)
        XCTAssertEqual(m.headline, "$8 over your $70 budget")
        XCTAssertLessThanOrEqual(m.bandEnd, 1)
    }

    func testMidExactlyAtBudgetIsNotOver() throws {
        // The planner only says over_budget when weekMid > budget.
        let m = try XCTUnwrap(BudgetMeter(low: 60, mid: 70, high: 80, budget: 70))
        XCTAssertEqual(m.state, .close)
    }

    func testTinyOverageNeverSaysZeroDollars() throws {
        let m = try XCTUnwrap(BudgetMeter(low: 69, mid: 70.2, high: 72, budget: 70))
        XCTAssertEqual(m.state, .over)
        XCTAssertEqual(m.headline, "$1 over your $70 budget")
    }

    func testIdenticalLowAndHighStaysVisibleAndSaysAbout() throws {
        let m = try XCTUnwrap(BudgetMeter(low: 20, mid: 20, high: 20, budget: 70))
        XCTAssertEqual(m.state, .under)
        XCTAssertEqual(m.headline, "About $50 under your $70 budget")
        XCTAssertGreaterThanOrEqual(m.bandEnd - m.bandStart, BudgetMeter.minBandWidth - 0.0001)
    }

    func testVeryCheapWeekAgainstHugeBudgetKeepsBandVisible() throws {
        let m = try XCTUnwrap(BudgetMeter(low: 1, mid: 1.5, high: 2, budget: 300))
        XCTAssertEqual(m.state, .under)
        XCTAssertGreaterThanOrEqual(m.bandEnd - m.bandStart, BudgetMeter.minBandWidth - 0.0001)
        XCTAssertLessThanOrEqual(m.bandEnd, 1)
    }

    func testOutOfOrderInputsAreRepaired() throws {
        let m = try XCTUnwrap(BudgetMeter(low: 28, mid: 24, high: 20, budget: 70))
        XCTAssertEqual(m.state, .under)
        XCTAssertLessThanOrEqual(m.bandStart, m.bandEnd)
        XCTAssertEqual(m.headline, "$42–$50 under your $70 budget")
    }

    func testSpokenSummary() throws {
        let m = try XCTUnwrap(BudgetMeter(low: 20, mid: 24, high: 28, budget: 70))
        XCTAssertEqual(m.spokenSummary(low: 20, high: 28),
                       "Dinners cost 20 to 28 dollars. $42–$50 under your $70 budget")
    }
}
