import Foundation
import Observation
import RascalPlanner

/// Holds the household's answers and the current week. All planning is on-device and offline.
@Observable
final class PlanStore {
    var household = Household()
    var plan: Plan?
    var loadError: String?
    private var library: Library?
    private var shuffleCount: UInt64 = 0

    init() {
        household.adults = 2
        household.kids = 0
        household.budget = 70
        household.dinners = 5
        load()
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

    func makePlan() {
        guard let library else { return }
        shuffleCount = 0
        bought = []
        household.pantry = []
        plan = Planner.planWeek(library, household, seed: 0)
    }

    /// New week; anything the user locked stays.
    func reshuffle() {
        guard let library, let current = plan else { return }
        shuffleCount += 1
        bought = []
        plan = Planner.reshuffle(library, household, meals: current.meals, seed: shuffleCount)
    }

    // MARK: Grocery list

    /// Ingredient ids ticked off while shopping.
    var bought: Set<String> = []

    func toggleBought(_ id: String) {
        if bought.contains(id) { bought.remove(id) } else { bought.insert(id) }
    }

    /// "I already have this": the same dinners, priced again without it.
    func haveAtHome(_ ingredientId: String) {
        guard let library, let current = plan else { return }
        household.pantry.insert(ingredientId)
        var p = Planner.planWeek(library, household, seed: 0, locked: current.meals.map { $0.recipeId })
        for i in p.meals.indices {
            if let old = current.meals.first(where: { $0.recipeId == p.meals[i].recipeId }) {
                p.meals[i].locked = old.locked
            }
        }
        plan = p
    }

    // MARK: Swap

    /// Replacements for one dinner, best first, with what each does to the week.
    func swapOptions(_ index: Int, k: Int = 5) -> [SwapOption] {
        guard let library, let p = plan, p.meals.indices.contains(index) else { return [] }
        return Planner.swapOptions(library, household, meals: p.meals, index: index, k: k)
    }

    /// Replace one dinner and price the week again. The new dinner keeps the old one's day and stays locked.
    func applySwap(_ index: Int, _ option: SwapOption) {
        guard let library, let current = plan, current.meals.indices.contains(index) else { return }
        var ids = current.meals.map { $0.recipeId }
        ids[index] = option.recipeId
        var p = Planner.planWeek(library, household, seed: 0, locked: ids)
        if let from = p.meals.firstIndex(where: { $0.recipeId == option.recipeId }), from != index,
           p.meals.indices.contains(index) {
            let moved = p.meals.remove(at: from)
            p.meals.insert(moved, at: index)
        }
        for i in p.meals.indices {
            let id = p.meals[i].recipeId
            p.meals[i].locked = id == option.recipeId ? true : (current.meals.first { $0.recipeId == id }?.locked ?? false)
        }
        bought = []
        plan = p
    }

    func toggleLock(_ index: Int) {
        guard var p = plan, p.meals.indices.contains(index) else { return }
        p.meals[index].locked.toggle()
        plan = p
    }
}
