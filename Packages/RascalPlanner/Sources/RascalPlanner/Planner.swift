import Foundation

// A line-for-line port of rascal_data/planner.py. Keep the two in step: the golden tests compare them.

func cookServings(_ h: Household, _ r: PlanRecipe) -> Int {
    let base = h.portions * (h.leftoversLunch && r.leftoversOk ? Tuning.lunchFactor : 1.0)
    return max(1, Int((base - 1e-9).rounded(.up)))
}

// MARK: - Optimizer

final class Search {
    let h: Household
    let c: Coster
    let variety: Double
    let costWeight: Double
    let useJitter: Bool
    var rng: Prng
    private var jit: [String: Double] = [:]

    init(_ h: Household, _ coster: Coster, rng: Prng, variety: Double, costWeight: Double = 1.0, jitter: Bool = true) {
        self.h = h; c = coster; self.rng = rng; self.variety = variety
        self.costWeight = costWeight; useJitter = jitter
    }

    func jitter(_ r: PlanRecipe) -> Double {
        if !useJitter { return 0 }
        if let v = jit[r.id] { return v }
        let v = rng.random() * Tuning.jitter
        jit[r.id] = v
        return v
    }

    func penalties(_ chosen: [PlanRecipe]) -> Double {
        var cuisines = Set<String>()
        for r in chosen { cuisines.insert(r.cuisine) }
        var p = Tuning.cuisineRepeat * Double(chosen.count - cuisines.count)
        var proteinCounts: [String: Int] = [:]
        for r in chosen { proteinCounts[r.protein, default: 0] += 1 }
        var extra = 0
        for (protein, n) in proteinCounts where protein != "veg" { extra += n - 1 }
        p += Tuning.proteinRepeat * Double(extra)
        for r in chosen {
            if h.leftoversLunch && !r.leftoversOk { p += Tuning.leftoverMiss }
            if r.difficulty == "hard" { p += Tuning.hardRecipe }
        }
        var js = 0.0
        for r in chosen { js += jitter(r) }
        return p * variety + js * variety
    }

    func objective(_ chosen: [PlanRecipe]) -> Double {
        let b = c.price(chosen.map { ($0, cookServings(h, $0)) })
        var v = costWeight * (b.weekMid + Tuning.stockUpWeight * b.stockUp) + penalties(chosen)
        if let budget = h.dinnerBudget {
            if b.weekMid > budget {
                v += Tuning.budgetPenalty * (b.weekMid - budget)
            } else if b.weekMid > Tuning.comfortZone * budget {
                v += Tuning.comfortPenalty * (b.weekMid - Tuning.comfortZone * budget)
            }
        }
        return v
    }

    /// Greedy fill, then swap local search. One dish (family) appears at most once.
    func run(candidates: [PlanRecipe], locked: [PlanRecipe], n: Int) -> [PlanRecipe] {
        var chosen = locked
        var pool = candidates.filter { c in
            !chosen.contains(where: { $0.id == c.id }) && !chosen.contains(where: { $0.family == c.family })
        }
        while chosen.count < n && !pool.isEmpty {
            var best = pool[0]
            var bestV = objective(chosen + [pool[0]])
            for c in pool.dropFirst() {
                let v = objective(chosen + [c])
                if v < bestV { best = c; bestV = v }
            }
            chosen.append(best)
            pool = pool.filter { $0.family != best.family }
        }
        for _ in 0..<8 {
            var improved = false
            if locked.count < chosen.count {
                for pos in locked.count..<chosen.count {
                    var others = Set<String>()
                    for (i, r) in chosen.enumerated() where i != pos { others.insert(r.family) }
                    let cur = objective(chosen)
                    var bestC: PlanRecipe? = nil
                    var bestV = cur
                    for c in candidates {
                        if c.id == chosen[pos].id || chosen.contains(where: { $0.id == c.id }) || others.contains(c.family) {
                            continue
                        }
                        var trial = chosen
                        trial[pos] = c
                        let v = objective(trial)
                        if v < bestV - 1e-9 { bestC = c; bestV = v }
                    }
                    if let b = bestC { chosen[pos] = b; improved = true }
                }
            }
            if !improved { break }
        }
        return chosen
    }
}

/// Quick dinners early in the week, longer cooks later; avoid the same protein back to back.
func orderDays(_ meals: [PlanRecipe]) -> [PlanRecipe] {
    var ordered = meals.sorted { a, b in
        a.totalMinutes != b.totalMinutes ? a.totalMinutes < b.totalMinutes : a.id < b.id
    }
    if ordered.count > 2 {
        for i in 1..<(ordered.count - 1) {
            if ordered[i].protein == ordered[i - 1].protein && ordered[i - 1].protein != "veg" {
                if i + 1 < ordered.count {
                    for j in (i + 1)..<ordered.count where ordered[j].protein != ordered[i - 1].protein {
                        ordered.swapAt(i, j)
                        break
                    }
                }
            }
        }
    }
    return ordered
}

func build(_ h: Household, _ coster: Coster, _ chosen: [PlanRecipe], lockedIds: Set<String>) -> Plan {
    let items = chosen.map { ($0, cookServings(h, $0)) }
    var b = coster.price(items, detail: true)
    var costByTitle: [String: Double] = [:]
    for line in b.lines {
        if line.owned || line.usedIn.isEmpty { continue }
        // a line's weekly cost is shared by the meals that use it, in proportion to what they use
        var order: [String] = []
        var weights: [String: Double] = [:]
        for (r, s) in items {
            for ri in r.ingredients where ri.id == line.ingredientId && !ri.optional {
                if weights[r.title] == nil { order.append(r.title); weights[r.title] = 0 }
                weights[r.title]! += ri.qty * Double(s) / Double(r.servings)
            }
        }
        var total = 0.0
        for t in order { total += weights[t]! }
        if total == 0 { total = 1.0 }
        for t in order { costByTitle[t, default: 0] += line.weekMid * weights[t]! / total }
    }
    let meals = items.map { (r, s) in
        PlanMeal(recipeId: r.id, title: r.title, cuisine: r.cuisine, protein: r.protein, minutes: r.totalMinutes,
                 servings: s, cost: pyRound(costByTitle[r.title] ?? 0, 2), locked: lockedIds.contains(r.id))
    }
    var status = "ok"
    var note = ""
    if let budget = h.dinnerBudget, b.weekMid > budget {
        status = "over_budget"; note = "This budget is a tough heist."
    }
    b.lines.sort { a, c in a.category != c.category ? a.category < c.category : a.name < c.name }
    return Plan(meals: meals, lines: b.lines, weekLow: pyRound(b.weekLow, 2), weekMid: pyRound(b.weekMid, 2),
                weekHigh: pyRound(b.weekHigh, 2), registerTotal: pyRound(b.register, 2),
                stockUp: pyRound(b.stockUp, 2), budget: h.dinnerBudget, status: status, note: note)
}

// MARK: - Public API

public enum Planner {
    /// Plan `h.dinners` dinners. `locked` recipe ids stay; `exclude` ids are never picked.
    public static func planWeek(_ lib: Library, _ h: Household, seed: UInt64 = 0, locked: [String] = [],
                                exclude: Set<String> = [], cheapest: Bool = false) -> Plan {
        let coster = Coster(h, lib)
        var lockedRecipes: [PlanRecipe] = []
        for id in locked { if let r = lib.byId[id] { lockedRecipes.append(r) } }
        lockedRecipes = Array(lockedRecipes.prefix(h.dinners))
        let lockedFamilies = Set(lockedRecipes.map { $0.family })
        let cands = lib.eligible(h, exclude: exclude).filter { !lockedFamilies.contains($0.family) }
        let n = min(h.dinners, cands.count + lockedRecipes.count)
        if n == 0 {
            return Plan(meals: [], lines: [], weekLow: 0, weekMid: 0, weekHigh: 0, registerTotal: 0, stockUp: 0,
                        budget: h.dinnerBudget, status: "not_enough_recipes",
                        note: "No recipes fit these rules yet. Try relaxing a food or the kitchen.")
        }

        func solve(_ variety: Double, _ costWeight: Double, _ sd: UInt64, _ count: Int) -> [PlanRecipe] {
            let s = Search(h, coster, rng: Prng(seed: sd), variety: variety, costWeight: costWeight)
            return s.run(candidates: cands, locked: Array(lockedRecipes.prefix(count)), n: count)
        }

        let lockedIds = Set(lockedRecipes.map { $0.id })
        let slack = h.dinnerBudget != nil ? Tuning.slackCostWeight : 0.5
        let chosen = cheapest ? solve(0.2, 1.0, seed, n) : solve(1.0, slack, seed, n)
        var plan = build(h, coster, orderDays(chosen), lockedIds: lockedIds)

        if plan.status == "over_budget" && !cheapest {
            let cheap = solve(0.15, 1.0, seed, n)           // money is tight: cost first, variety second
            let cheapPlan = build(h, coster, orderDays(cheap), lockedIds: lockedIds)
            if cheapPlan.weekMid < plan.weekMid { plan = cheapPlan }
        }
        if plan.status == "over_budget" {
            var alt = Alternatives(cheapestWeek: plan.weekMid)
            var fewer = n - 1
            while fewer >= 1 {                                // how many dinners would fit?
                let sub = build(h, coster, orderDays(solve(0.15, 1.0, seed, fewer)), lockedIds: [])
                if sub.weekMid <= (h.dinnerBudget ?? 0) {
                    alt.dinnersThatFit = fewer
                    alt.dinnersThatFitCost = sub.weekMid
                    break
                }
                fewer -= 1
            }
            plan.alternatives = alt
            plan.note = "This budget is a tough heist. The cheapest week I can do is $"
                + String(format: "%.0f", plan.weekMid) + "."
            if let f = alt.dinnersThatFit, let fc = alt.dinnersThatFitCost {
                plan.note += " Or \(f) dinners for $" + String(format: "%.0f", fc) + "."
            }
        } else if n < h.dinners {
            plan.note = "Only \(n) dinners fit these rules."
        }
        return plan
    }

    /// Best replacements for meal `index`, with the cost change and what it shares with the rest.
    public static func swapOptions(_ lib: Library, _ h: Household, meals: [PlanMeal], index: Int,
                                   k: Int = 3, exclude: Set<String> = []) -> [SwapOption] {
        let coster = Coster(h, lib)
        let current = meals.map { lib.byId[$0.recipeId]! }
        var others = current
        others.remove(at: index)
        let families = Set(current.map { $0.family })
        var taken = Set(lib.recipes.filter { families.contains($0.family) }.map { $0.id })
        taken.formUnion(exclude)
        let base = coster.price(current.map { ($0, cookServings(h, $0)) })
        let search = Search(h, coster, rng: Prng(seed: 0), variety: 1.0, jitter: false)
        let owned = h.owned()
        var ranked: [(score: Double, order: Int, option: SwapOption)] = []
        for (order, r) in lib.eligible(h, exclude: taken).enumerated() {
            var trial = others
            trial.insert(r, at: index)
            let b = coster.price(trial.map { ($0, cookServings(h, $0)) })
            let score = search.objective(trial)
            let mine = Set(r.ingredients.filter { !$0.optional }.map { $0.id }).subtracting(owned)
            var shared = Set<String>()
            for m in meals where m.recipeId != meals[index].recipeId {
                let other = lib.byId[m.recipeId]!
                let theirs = Set(other.ingredients.filter { !$0.optional }.map { $0.id })
                if !theirs.isDisjoint(with: mine) { shared.insert(other.title) }
            }
            ranked.append((score, order, SwapOption(
                recipeId: r.id, title: r.title, cuisine: r.cuisine, minutes: r.totalMinutes,
                newWeekCost: pyRound(b.weekMid, 2), costChange: pyRound(b.weekMid - base.weekMid, 2),
                sharesWith: shared.sorted())))
        }
        ranked.sort { $0.score != $1.score ? $0.score < $1.score : $0.order < $1.order }   // stable
        var out: [SwapOption] = []
        var seen = Set<String>()
        for r in ranked {                                  // one option per dish: its best version
            let family = lib.byId[r.option.recipeId]!.family
            if seen.contains(family) { continue }
            seen.insert(family)
            out.append(r.option)
            if out.count == k { break }
        }
        return out
    }

    /// New week: locked meals stay, everything else is replaced by something different.
    public static func reshuffle(_ lib: Library, _ h: Household, meals: [PlanMeal], seed: UInt64 = 1) -> Plan {
        let locked = meals.filter { $0.locked }.map { $0.recipeId }
        let dropped = Set(meals.filter { !$0.locked }.compactMap { lib.byId[$0.recipeId]?.family })
        let exclude = Set(lib.recipes.filter { dropped.contains($0.family) }.map { $0.id })
        return planWeek(lib, h, seed: seed, locked: locked, exclude: exclude)
    }
}
