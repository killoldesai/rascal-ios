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
    private var library: Library?
    private var shuffleCount: UInt64 = 0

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
            library = Library(bundle: try DataBundle.decode(try Data(contentsOf: url)))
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
                               shuffleCount: shuffleCount, cooked: cooked.sorted())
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
        plan = Planner.planWeek(library, household, seed: 0)
        save()
    }

    /// New week; anything the user locked stays.
    func reshuffle() {
        guard let library, let current = plan else { return }
        shuffleCount += 1
        bought = []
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
        shuffleCount = 0
        household = Household()
        household.adults = 2
        household.kids = 0
        household.budget = 70
        household.dinners = 5
        publishSnapshot()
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
        if let p = rebuild(ids: current.meals.map { $0.recipeId }, locks: flags) { plan = p }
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
        if let p = rebuild(ids: ids, locks: flags) {
            bought = []
            plan = p
            save()
        }
    }

    func toggleLock(_ index: Int) {
        guard var p = plan, p.meals.indices.contains(index) else { return }
        p.meals[index].locked.toggle()
        plan = p
        save()
    }
}
