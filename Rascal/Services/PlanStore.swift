import Foundation
import Observation
import RascalPlanner
import WidgetKit

/// Everything worth keeping between launches. Plans are stored as recipe ids and rebuilt on launch,
/// so a new recipe bundle can never leave a saved week that doesn't match the data.
private struct SavedState: Codable {
    var version = 1
    var household: Household
    var mealIds: [String]
    var locked: [Bool]
    var bought: [String]
    var shuffleCount: UInt64
    var cooked: [String]? = nil          // added later; older saves simply don't have it
    var history: [WeekRecord]? = nil
    var receiptPrices: [String: Double]? = nil
    var weekRecordId: UUID? = nil
}

/// What Undo needs after a swap: the week as it was, and the words for the toast. In memory only.
struct SwapUndo: Identifiable, Equatable {
    let id = UUID()
    let previousPlan: Plan
    let previousBought: Set<String>
    let title: String
    let costChange: Double

    static func == (a: SwapUndo, b: SwapUndo) -> Bool { a.id == b.id }

    var changeText: String {
        if abs(costChange) < 0.005 { return "Same cost" }
        return (costChange < 0 ? "Saves $" : "Adds $") + String(format: "%.2f", abs(costChange))
    }
}

/// Holds the household's answers and the current week. All planning is on-device and offline.
@Observable
final class PlanStore {
    var household = Household()
    var plan: Plan?
    var loadError: String?
    /// Ingredient ids ticked off while shopping.
    var bought: Set<String> = []
    /// Recipe ids of dinners marked "I cooked it" this week.
    var cooked: Set<String> = []
    /// Set by a swap so the Plan screen can offer Undo for a few seconds.
    private(set) var swapUndo: SwapUndo?
    /// True right after onboarding planned the first week, so the Plan screen can play its reveal once.
    var justPlanned = false
    private var library: Library?
    private var bundle: DataBundle?
    private var shuffleCount: UInt64 = 0

    /// Finished weeks, with the receipt total when there was one.
    var history: [WeekRecord] = []
    /// Unit prices learned from receipts, applied on top of the bundled prices.
    private(set) var receiptPrices: [String: Double] = [:]
    /// The receipt just read, for the reveal screen.
    var lastReceipt: ReceiptResult?
    private var weekRecordId: UUID?

    private static var stateURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("rascal-state.json")
    }

    init() {
        household.adults = 2
        household.kids = 0
        household.budget = 70
        household.dinners = 5
        load()
        if ProcessInfo.processInfo.arguments.contains("-reset-state") {
            try? FileManager.default.removeItem(at: Self.stateURL)      // UI tests start from a clean slate
        } else {
            restore()
            publishSnapshot()          // the widget shows the saved week as soon as the app has opened once
        }
    }

    private func load() {
        do {
            guard let url = Bundle.main.url(forResource: "plan-bundle", withExtension: "json") else {
                loadError = "Recipe data is missing from the app."
                return
            }
            let decoded = try DataBundle.decode(try Data(contentsOf: url))
            bundle = decoded
            library = Library(bundle: decoded)
        } catch {
            loadError = "Couldn't read the recipe data: \(error.localizedDescription)"
        }
    }

    var recipeCount: Int { library?.count ?? 0 }

    /// A planned meal's recipe, scaled to the servings the plan cooks.
    func rendered(_ meal: PlanMeal) -> RenderedRecipe? {
        library?.rendered(recipeId: meal.recipeId, servings: meal.servings)
    }

    // MARK: Saving

    /// Tell the home-screen widget what's cooking next (it reads this from the shared App Group).
    private func publishSnapshot() {
        var snap = TonightSnapshot.empty
        if let plan, !plan.meals.isEmpty {
            let days = ["MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN"]
            let done = plan.meals.filter { cooked.contains($0.recipeId) }.count
            snap = TonightSnapshot(planned: true, title: "", day: "", minutes: 0, cost: 0,
                                   cooked: done, total: plan.meals.count, allDone: nextUp == nil, updated: Date())
            if let next = nextUp {
                snap.title = next.meal.title
                snap.day = days[next.index % days.count]
                snap.minutes = next.meal.minutes
                snap.cost = next.meal.cost
            }
        }
        snap.write()
        WidgetCenter.shared.reloadAllTimelines()
    }

    func save() {
        publishSnapshot()
        guard let plan else { return }
        let state = SavedState(household: household, mealIds: plan.meals.map { $0.recipeId },
                               locked: plan.meals.map { $0.locked }, bought: bought.sorted(),
                               shuffleCount: shuffleCount, cooked: cooked.sorted(),
                               history: history, receiptPrices: receiptPrices, weekRecordId: weekRecordId)
        do {
            let data = try JSONEncoder().encode(state)
            let url = Self.stateURL
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
        } catch {
            // Saving is a convenience; never interrupt planning because the disk said no.
        }
    }

    private func restore() {
        guard library != nil,
              let data = try? Data(contentsOf: Self.stateURL),
              let state = try? JSONDecoder().decode(SavedState.self, from: data),
              state.version == 1, !state.mealIds.isEmpty else { return }
        household = state.household
        shuffleCount = state.shuffleCount
        history = state.history ?? []
        weekRecordId = state.weekRecordId
        receiptPrices = state.receiptPrices ?? [:]
        applyReceiptPrices()
        var flags: [String: Bool] = [:]
        for (id, locked) in zip(state.mealIds, state.locked) { flags[id] = locked }
        if let rebuilt = rebuild(ids: state.mealIds, locks: flags) {
            plan = rebuilt
            bought = Set(state.bought)
            cooked = Set(state.cooked ?? [])
            cooked.formIntersection(rebuilt.meals.map { $0.recipeId })
        }
    }

    // MARK: Planning

    /// The same dinners in the same order, priced again (after a pantry or swap change, or on launch).
    private func rebuild(ids: [String], locks: [String: Bool]) -> Plan? {
        guard let library else { return nil }
        var p = Planner.planWeek(library, household, seed: 0, locked: ids)
        guard !p.meals.isEmpty else { return nil }
        var ordered: [PlanMeal] = []
        for id in ids { if let m = p.meals.first(where: { $0.recipeId == id }) { ordered.append(m) } }
        ordered += p.meals.filter { m in !ids.contains(m.recipeId) }        // anything the planner added
        p.meals = ordered
        for i in p.meals.indices { p.meals[i].locked = locks[p.meals[i].recipeId] ?? false }
        return p
    }

    func makePlan() {
        guard let library else { return }
        shuffleCount = 0
        bought = []
        cooked = []
        weekRecordId = nil
        swapUndo = nil
        plan = Planner.planWeek(library, household, seed: 0)
        if ProcessInfo.processInfo.arguments.contains("-stub-cooked-all"), let plan {
            cooked = Set(plan.meals.map { $0.recipeId })            // UI tests: jump to the end of the week
        }
        save()
    }

    /// New week; anything the user locked stays.
    func reshuffle() {
        guard let library, let current = plan else { return }
        shuffleCount += 1
        bought = []
        swapUndo = nil
        cooked.formIntersection(current.meals.filter { $0.locked }.map { $0.recipeId })
        plan = Planner.reshuffle(library, household, meals: current.meals, seed: shuffleCount)
        save()
    }

    /// Wipe everything Rascal keeps on this phone about the household and the week.
    func startOver() {
        try? FileManager.default.removeItem(at: Self.stateURL)
        plan = nil
        bought = []
        cooked = []
        swapUndo = nil
        shuffleCount = 0
        history = []
        receiptPrices = [:]
        weekRecordId = nil
        lastReceipt = nil
        applyReceiptPrices()
        household = Household()
        household.adults = 2
        household.kids = 0
        household.budget = 70
        household.dinners = 5
        publishSnapshot()
    }

    // MARK: Weeks and receipts

    /// The price book the planner uses: bundled prices, with what receipts taught us on top.
    private func applyReceiptPrices() {
        guard let bundle else { return }
        library = Library(bundle: receiptPrices.isEmpty ? bundle : bundle.adding(prices: ReceiptParser.priceRows(receiptPrices)))
    }

    /// The history record for the current week, created the first time it is needed.
    private func currentRecordIndex() -> Int? {
        if let id = weekRecordId, let i = history.firstIndex(where: { $0.id == id }) { return i }
        guard let plan, !plan.meals.isEmpty else { return nil }
        let record = WeekRecord(finished: Date(), dinners: plan.meals.count, dinnerCost: plan.weekMid,
                                registerPlanned: plan.registerTotal, budget: plan.budget)
        history.append(record)
        weekRecordId = record.id
        return history.count - 1
    }

    /// Every dinner cooked: the week goes into the history.
    func finishWeek() {
        _ = currentRecordIndex()
        save()
    }

    /// Read a receipt's text. Returns nil when no total could be found (the caller asks for it by hand).
    func processReceipt(text: String) -> ReceiptResult? {
        let parsed = ReceiptParser.parse(text)
        guard let total = parsed.total, total > 0 else { return nil }
        return recordReceipt(total: total, parsed: parsed)
    }

    @discardableResult
    func recordReceipt(total: Double, parsed: ParsedReceipt?) -> ReceiptResult {
        var planned = plan?.registerTotal ?? total
        var learned = 0
        var friendly: [String: String] = [:]
        if let parsed {
            let seen = ReceiptParser.observations(from: parsed, catalog: catalogItems)
            learned = seen.count
            let names = Dictionary(uniqueKeysWithValues: catalogItems.map { ($0.id, $0.name) })
            for o in seen { friendly[o.line] = names[o.ingredientId] }
            if !seen.isEmpty {
                for o in seen { receiptPrices[o.ingredientId] = o.unitPrice }
                applyReceiptPrices()
                repriceCurrentPlan()
            }
        }
        var sum = total
        var count = 1
        if let i = currentRecordIndex() {
            sum = (history[i].actual ?? 0) + total               // more than one shop? the receipts add up
            count = (history[i].receipts ?? (history[i].actual == nil ? 0 : 1)) + 1
            history[i].actual = sum
            history[i].receipts = count
            history[i].store = parsed?.store ?? history[i].store
            history[i].finished = Date()
            planned = history[i].registerPlanned
        }
        let result = ReceiptResult(store: parsed?.store, date: Date(), planned: planned, actual: sum, receipts: count,
                                   itemsLearned: learned, roast: Roast.line(parsed: parsed, actual: sum, planned: planned, friendly: friendly))
        lastReceipt = result
        save()
        return result
    }

    /// Everything kept compared with the plan, across all weeks with a receipt.
    var stashedTotal: Double { history.reduce(0) { $0 + $1.stashed } }

    /// Weeks in a row, ending with the latest, where the dinners came in under the budget.
    var underBudgetStreak: Int {
        var n = 0
        for record in history.sorted(by: { $0.finished < $1.finished }).reversed() {
            if record.underBudget { n += 1 } else { break }
        }
        return n
    }

    // MARK: Cooking

    func markCooked(_ recipeId: String) {
        cooked.insert(recipeId)
        save()
    }

    /// The next dinner not yet cooked, in the order of the week.
    var nextUp: (index: Int, meal: PlanMeal)? {
        guard let plan else { return nil }
        for (i, m) in plan.meals.enumerated() where !cooked.contains(m.recipeId) { return (i, m) }
        return nil
    }

    // MARK: Grocery list

    func toggleBought(_ id: String) {
        if bought.contains(id) { bought.remove(id) } else { bought.insert(id) }
        save()
    }

    /// "I already have this": the same dinners, priced again without it.
    func haveAtHome(_ ingredientId: String) {
        household.pantry.insert(ingredientId)
        repriceCurrentPlan()
        save()
    }

    // MARK: Pantry

    /// Everything that can be on the shelf: the catalog, minus tap water.
    var catalogItems: [Ingredient] {
        (library?.catalog.values.filter { !$0.free } ?? []).sorted { $0.name < $1.name }
    }

    func togglePantry(_ ingredientId: String) {
        if household.pantry.contains(ingredientId) { household.pantry.remove(ingredientId) }
        else { household.pantry.insert(ingredientId) }
        repriceCurrentPlan()
        save()
    }

    func setAssumeBasics(_ on: Bool) {
        household.assumeBasics = on
        repriceCurrentPlan()
        save()
    }

    /// What the pantry takes off this week's bill.
    var pantrySavings: Double {
        guard let library, let p = plan, !p.meals.isEmpty else { return 0 }
        var empty = household
        empty.pantry = []
        let without = Planner.planWeek(library, empty, seed: 0, locked: p.meals.map { $0.recipeId })
        return max(0, without.weekMid - p.weekMid)
    }

    /// The same dinners, in the same order, priced again (a pantry change doesn't re-plan the week).
    private func repriceCurrentPlan() {
        guard let current = plan else { return }
        var flags: [String: Bool] = [:]
        for m in current.meals { flags[m.recipeId] = m.locked }
        if let p = rebuild(ids: current.meals.map { $0.recipeId }, locks: flags) {
            swapUndo = nil
            plan = p
        }
    }

    // MARK: Swap

    /// Replacements for one dinner, best first, with what each does to the week.
    func swapOptions(_ index: Int, k: Int = 5) -> [SwapOption] {
        guard let library, let p = plan, p.meals.indices.contains(index) else { return [] }
        return Planner.swapOptions(library, household, meals: p.meals, index: index, k: k)
    }

    /// Replace one dinner and price the week again. The new dinner keeps the old one's day and stays locked.
    func applySwap(_ index: Int, _ option: SwapOption) {
        guard let current = plan, current.meals.indices.contains(index) else { return }
        var ids = current.meals.map { $0.recipeId }
        ids[index] = option.recipeId
        var flags: [String: Bool] = [:]
        for m in current.meals { flags[m.recipeId] = m.locked }
        flags[option.recipeId] = true
        let before = current
        let boughtBefore = bought
        if let p = rebuild(ids: ids, locks: flags) {
            bought = []
            plan = p
            swapUndo = SwapUndo(previousPlan: before, previousBought: boughtBefore,
                                title: option.title, costChange: option.costChange)
            save()
        }
    }

    /// Put the week back the way it was before the last swap.
    func undoSwap() {
        guard let undo = swapUndo else { return }
        plan = undo.previousPlan
        bought = undo.previousBought
        swapUndo = nil
        save()
    }

    /// The toast went away (timed out, or the week changed some other way).
    func clearSwapUndo() {
        swapUndo = nil
    }

    func toggleLock(_ index: Int) {
        guard var p = plan, p.meals.indices.contains(index) else { return }
        p.meals[index].locked.toggle()
        swapUndo = nil
        plan = p
        save()
    }
}
