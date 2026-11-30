import XCTest
@testable import RascalPlanner

// The Python planner (rascal-backend) wrote these expected weeks. The Swift port must reproduce them.

struct ExpectedLine: Decodable {
    let ingredientId: String
    let registerMid: Double
    let weekMid: Double
    let owned: Bool
    let assumed: Bool
    let packs: [[AnyCodable]]
}

/// A JSON value that is either a string or a number (pack lists are [label, count]).
struct AnyCodable: Decodable {
    let string: String?
    let int: Int?
    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        string = try? c.decode(String.self)
        int = try? c.decode(Int.self)
    }
}

struct ExpectedAlternatives: Decodable {
    let cheapestWeek: Double?
    let dinnersThatFit: Int?
    let dinnersThatFitCost: Double?
}

struct ExpectedPlan: Decodable {
    let status: String
    let mealIds: [String]
    let locked: [Bool]
    let weekLow: Double
    let weekMid: Double
    let weekHigh: Double
    let registerTotal: Double
    let stockUp: Double
    let budget: Double?
    let alternatives: ExpectedAlternatives
    let mealCosts: [Double]
    let lines: [ExpectedLine]
}

struct PlanCase: Decodable {
    let name: String
    let household: Household
    let seed: UInt64
    let cheapest: Bool
    let expected: ExpectedPlan
}

struct ExpectedSwap: Decodable {
    let recipeId: String
    let title: String
    let newWeekCost: Double
    let costChange: Double
    let sharesWith: [String]
}

struct SwapCase: Decodable {
    let name: String
    let household: Household
    let mealIds: [String]
    let index: Int
    let k: Int
    let expected: [ExpectedSwap]
}

struct ShuffleMeal: Decodable { let id: String; let locked: Bool }

struct ShuffleCase: Decodable {
    let name: String
    let household: Household
    let meals: [ShuffleMeal]
    let seed: UInt64
    let expected: ExpectedPlan
}

struct RenderCase: Decodable {
    let servings: Int
    let ingredients: [String]
    let steps: [String]
}

struct RenderRecipe: Decodable {
    let id: String
    let baseServings: Int
    let cases: [RenderCase]
}

struct Golden: Decodable {
    let plans: [PlanCase]
    let swaps: [SwapCase]
    let reshuffles: [ShuffleCase]
    let renders: [RenderRecipe]
}

final class GoldenTests: XCTestCase {
    static func fixture(_ name: String) throws -> Data {
        let url = try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures"))
        return try Data(contentsOf: url)
    }

    static func loadLibrary() throws -> Library {
        Library(bundle: try DataBundle.decode(try fixture("bundle")))
    }

    static func loadGolden() throws -> Golden {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return try d.decode(Golden.self, from: try fixture("golden"))
    }

    let tol = 0.0101

    /// Compares a plan with the Python one; returns human-readable differences.
    func diff(_ name: String, _ got: Plan, _ want: ExpectedPlan) -> [String] {
        var out: [String] = []
        func num(_ label: String, _ a: Double, _ b: Double) {
            if abs(a - b) > tol { out.append("\(name): \(label) swift=\(a) python=\(b)") }
        }
        if got.status != want.status { out.append("\(name): status swift=\(got.status) python=\(want.status)") }
        let ids = got.meals.map { $0.recipeId }
        if ids != want.mealIds { out.append("\(name): meals swift=\(ids) python=\(want.mealIds)") }
        if got.meals.map({ $0.locked }) != want.locked { out.append("\(name): locked flags differ") }
        num("week_low", got.weekLow, want.weekLow)
        num("week_mid", got.weekMid, want.weekMid)
        num("week_high", got.weekHigh, want.weekHigh)
        num("register", got.registerTotal, want.registerTotal)
        num("stock_up", got.stockUp, want.stockUp)
        if (got.budget == nil) != (want.budget == nil) { out.append("\(name): budget nil mismatch") }
        else if let a = got.budget, let b = want.budget { num("budget", a, b) }
        if let a = got.alternatives.cheapestWeek, let b = want.alternatives.cheapestWeek { num("alt cheapest", a, b) }
        if got.alternatives.dinnersThatFit != want.alternatives.dinnersThatFit {
            out.append("\(name): dinners_that_fit swift=\(String(describing: got.alternatives.dinnersThatFit)) python=\(String(describing: want.alternatives.dinnersThatFit))")
        }
        if got.meals.count == want.mealCosts.count {
            for (i, m) in got.meals.enumerated() { num("meal \(i) cost", m.cost, want.mealCosts[i]) }
        }
        if got.lines.count != want.lines.count {
            out.append("\(name): \(got.lines.count) grocery lines, python \(want.lines.count)")
        } else {
            for (g, w) in zip(got.lines, want.lines) {
                if g.ingredientId != w.ingredientId { out.append("\(name): line \(g.ingredientId) vs \(w.ingredientId)"); break }
                num("\(g.ingredientId) register", g.registerMid, w.registerMid)
                num("\(g.ingredientId) week", g.weekMid, w.weekMid)
                let gotPacks = g.packs.map { "\($0.label)x\($0.count)" }
                let wantPacks = w.packs.map { "\($0[0].string ?? "?")x\($0[1].int ?? -1)" }
                if gotPacks != wantPacks { out.append("\(name): \(g.ingredientId) packs swift=\(gotPacks) python=\(wantPacks)") }
            }
        }
        return out
    }

    func testPrngMatchesPython() {
        var r = Prng(seed: 0)
        XCTAssertEqual(r.nextU64(), 16294208416658607535)
    }

    func testFamilyNormalisation() {
        XCTAssertEqual(PlanRecipe.normalize("  Mom's Chicken & Rice!! (Easy) "), "mom s chicken rice easy")
    }

    func testPlansMatchPython() throws {
        let lib = try Self.loadLibrary()
        let golden = try Self.loadGolden()
        XCTAssertGreaterThan(golden.plans.count, 0)
        var problems: [String] = []
        for c in golden.plans {
            let plan = Planner.planWeek(lib, c.household, seed: c.seed, cheapest: c.cheapest)
            problems += diff(c.name, plan, c.expected)
        }
        if !problems.isEmpty { print("PLAN DIFFS (\(problems.count)):\n" + problems.prefix(60).joined(separator: "\n")) }
        XCTAssertTrue(problems.isEmpty, "\(problems.count) differences from the Python planner; first: \(problems.first ?? "")")
    }

    func testSwapOptionsMatchPython() throws {
        let lib = try Self.loadLibrary()
        let golden = try Self.loadGolden()
        var problems: [String] = []
        for c in golden.swaps {
            // the plan's meals only matter by id (titles are looked up from the library)
            let meals = c.mealIds.map { id -> PlanMeal in
                let r = lib.byId[id]!
                return PlanMeal(recipeId: id, title: r.title, cuisine: r.cuisine, protein: r.protein,
                                minutes: r.totalMinutes, servings: 0, cost: 0, locked: false)
            }
            let got = Planner.swapOptions(lib, c.household, meals: meals, index: c.index, k: c.k)
            let gotIds = got.map { $0.recipeId }
            let wantIds = c.expected.map { $0.recipeId }
            if gotIds != wantIds { problems.append("\(c.name): swaps swift=\(gotIds) python=\(wantIds)"); continue }
            for (g, w) in zip(got, c.expected) {
                if abs(g.newWeekCost - w.newWeekCost) > tol || abs(g.costChange - w.costChange) > tol || g.sharesWith != w.sharesWith {
                    problems.append("\(c.name): swap \(g.recipeId) cost/share differs")
                }
            }
        }
        if !problems.isEmpty { print("SWAP DIFFS:\n" + problems.joined(separator: "\n")) }
        XCTAssertTrue(problems.isEmpty, "\(problems.count) swap differences; first: \(problems.first ?? "")")
    }

    func testReshufflesMatchPython() throws {
        let lib = try Self.loadLibrary()
        let golden = try Self.loadGolden()
        var problems: [String] = []
        for c in golden.reshuffles {
            let meals = c.meals.map { m -> PlanMeal in
                let r = lib.byId[m.id]!
                return PlanMeal(recipeId: m.id, title: r.title, cuisine: r.cuisine, protein: r.protein,
                                minutes: r.totalMinutes, servings: 0, cost: 0, locked: m.locked)
            }
            let plan = Planner.reshuffle(lib, c.household, meals: meals, seed: c.seed)
            problems += diff(c.name, plan, c.expected)
        }
        if !problems.isEmpty { print("RESHUFFLE DIFFS:\n" + problems.prefix(30).joined(separator: "\n")) }
        XCTAssertTrue(problems.isEmpty, "\(problems.count) reshuffle differences; first: \(problems.first ?? "")")
    }

    func testRecipeTextMatchesPython() throws {
        let lib = try Self.loadLibrary()
        let golden = try Self.loadGolden()
        XCTAssertGreaterThan(golden.renders.count, 0)
        var problems: [String] = []
        for r in golden.renders {
            for c in r.cases {
                guard let got = lib.rendered(recipeId: r.id, servings: c.servings) else {
                    problems.append("\(r.id): no details"); continue
                }
                if got.ingredients != c.ingredients {
                    let pairs = zip(got.ingredients, c.ingredients).filter { $0 != $1 }.prefix(2)
                    problems.append("\(r.id) x\(c.servings): ingredients differ \(pairs.map { "swift='\($0)' python='\($1)'" })")
                }
                if got.steps.map({ $0.text }) != c.steps {
                    let pairs = zip(got.steps.map { $0.text }, c.steps).filter { $0 != $1 }.prefix(1)
                    problems.append("\(r.id) x\(c.servings): steps differ \(pairs.map { "swift='\($0)' python='\($1)'" })")
                }
            }
        }
        if !problems.isEmpty {
            print("RENDER DIFFS (\(problems.count)):\n" + problems.prefix(20).joined(separator: "\n"))
        }
        XCTAssertTrue(problems.isEmpty, "\(problems.count) text differences; first: \(problems.first ?? "")")
    }
}
