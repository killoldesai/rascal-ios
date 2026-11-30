import Foundation

struct Basket {
    var weekMid = 0.0
    var weekLow = 0.0
    var weekHigh = 0.0
    var register = 0.0
    var lines: [GroceryLine] = []
    var stockUp: Double { max(0.0, register - weekMid) }
}

/// Insertion-ordered running totals (the order of float additions must match the Python planner).
struct OrderedTotals {
    private(set) var keys: [String] = []
    private var values: [String: Double] = [:]

    mutating func add(_ key: String, _ amount: Double) {
        if values[key] == nil { keys.append(key); values[key] = 0 }
        values[key]! += amount
    }
    subscript(key: String) -> Double { values[key] ?? 0 }
}

/// Prices a set of (recipe, servings) the way a shopper pays for it: whole packs, shared across the week.
final class Coster {
    let h: Household
    let lib: Library
    let owned: Set<String>
    private var unitCache: [String: (price: Double, source: String, confidence: String, ratio: Double)] = [:]
    private struct CoverKey: Hashable { let id: String; let need: Int }
    private var coverCache: [CoverKey: (counts: [Int], cost: Double)] = [:]

    init(_ h: Household, _ lib: Library) {
        self.h = h; self.lib = lib; owned = h.owned()
    }

    func unit(_ iid: String) -> (price: Double, source: String, confidence: String, ratio: Double) {
        if let hit = unitCache[iid] { return hit }
        let ing = lib.catalog[iid]!
        let (price, source, conf) = lib.prices.lookup(ing, region: h.region)
        let ratio = price / ing.seedUnitPrice
        let v = (price, source, conf, min(2.0, max(0.5, ratio)))
        unitCache[iid] = v
        return v
    }

    /// Cheapest packs that cover `need`: (count per pack, cost). Ties go to less waste.
    func cover(_ iid: String, _ need: Double) -> (counts: [Int], cost: Double) {
        let key = CoverKey(id: iid, need: Int((need * 100).rounded()))
        if let hit = coverCache[key] { return hit }
        let packs = lib.catalog[iid]!.packs
        let ratio = unit(iid).ratio
        let price = packs.map { $0.seedPrice * ratio }
        // sorted(range(n), key=-qty), stable: first of the biggest packs
        var big = 0
        for i in 1..<packs.count where packs[i].qty > packs[big].qty { big = i }

        var best: (cost: Double, waste: Double, counts: [Int])? = nil
        let top = Int((need / packs[big].qty).rounded(.up))
        for a in 0...top {
            var counts = [Int](repeating: 0, count: packs.count)
            counts[big] = a
            let remaining = need - Double(a) * packs[big].qty
            var cost = Double(a) * price[big]
            if remaining > 1e-9 {
                // min over (n*price, n*qty, k, n) tuples
                var pick: (c: Double, w: Double, k: Int, n: Int)? = nil
                for k in 0..<packs.count {
                    let n = Int((remaining / packs[k].qty).rounded(.up))
                    let cand = (c: Double(n) * price[k], w: Double(n) * packs[k].qty, k: k, n: n)
                    if pick == nil || Coster.less(cand, pick!) { pick = cand }
                }
                counts[pick!.k] += pick!.n
                cost += pick!.c
            }
            var total = 0.0
            for i in 0..<packs.count { total += Double(counts[i]) * packs[i].qty }
            let waste = total - need
            let rounded = pyRound(cost, 6)
            if best == nil || rounded < best!.cost || (rounded == best!.cost && waste < best!.waste) {
                best = (rounded, waste, counts)
            }
        }
        let result = (counts: best!.counts, cost: best!.cost)
        coverCache[key] = result
        return result
    }

    private static func less(_ a: (c: Double, w: Double, k: Int, n: Int), _ b: (c: Double, w: Double, k: Int, n: Int)) -> Bool {
        if a.c != b.c { return a.c < b.c }
        if a.w != b.w { return a.w < b.w }
        if a.k != b.k { return a.k < b.k }
        return a.n < b.n
    }

    func price(_ items: [(PlanRecipe, Int)], detail: Bool = false) -> Basket {
        var need = OrderedTotals()
        var share: [String: [String]] = [:]          // ingredient -> titles that use it
        for (r, servings) in items {
            let k = Double(servings) / Double(r.servings)
            for ri in r.ingredients {
                if ri.optional || lib.catalog[ri.id]!.free { continue }   // tap water is never bought
                need.add(ri.id, ri.qty * k)
                if detail, !(share[ri.id]?.contains(r.title) ?? false) { share[ri.id, default: []].append(r.title) }
            }
        }
        var b = Basket()
        for iid in need.keys {
            let n = need[iid]
            let ing = lib.catalog[iid]!
            if owned.contains(iid) {
                if detail {
                    let assumed = Tuning.basics.contains(iid) && !h.pantry.contains(iid)
                    b.lines.append(GroceryLine(
                        ingredientId: iid, name: ing.name, category: ing.category, need: n, packs: [], leftover: 0,
                        registerMid: 0, weekMid: 0, weekLow: 0, weekHigh: 0, source: "owned", confidence: "high",
                        owned: true, assumed: assumed, shelfStable: Tuning.shelfStable.contains(ing.category),
                        usedIn: (share[iid] ?? []).sorted()))
                }
                continue
            }
            let (counts, register) = cover(iid, n)
            var totalQty = 0.0
            for (c, p) in zip(counts, ing.packs) { totalQty += Double(c) * p.qty }
            let stable = Tuning.shelfStable.contains(ing.category) || Tuning.keepsWell.contains(iid)
            let floor: Double
            if stable { floor = Tuning.minShelfShare }
            else if Tuning.freezerCategories.contains(ing.category) { floor = Tuning.freezerMinShare }
            else { floor = 1.0 }
            var week = register * max(floor, n / totalQty)
            week = min(week, register)
            let u = unit(iid)
            let (lo, hi) = Tuning.range[u.source]!
            b.weekMid += week
            b.weekLow += week * lo
            b.weekHigh += week * hi
            b.register += register
            if detail {
                var packList: [PackCount] = []
                for (c, p) in zip(counts, ing.packs) where c != 0 { packList.append(PackCount(label: p.label, count: c)) }
                b.lines.append(GroceryLine(
                    ingredientId: iid, name: ing.name, category: ing.category, need: n, packs: packList,
                    leftover: totalQty - n, registerMid: register, weekMid: week, weekLow: week * lo,
                    weekHigh: week * hi, source: u.source, confidence: u.confidence, owned: false, assumed: false,
                    shelfStable: stable, usedIn: (share[iid] ?? []).sorted()))
            }
        }
        return b
    }
}
