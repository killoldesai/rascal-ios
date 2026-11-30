import Foundation

// Port of rascal_data/scale.py: kitchen-friendly quantities and step text. Quantities live only in
// {{q:ingredient_id}} tokens, so changing servings updates the ingredient list and the steps together.

public struct RecipeLine: Codable, Equatable {
    public let ingredientId: String
    public let qty: Double          // as written for the recipe's own servings
    public let unit: String
    public let prep: String?
    public let optional: Bool
}

public struct RecipeStep: Codable, Equatable {
    public let text: String         // contains {{q:id}} tokens
    public let timerMinutes: Int?
}

public struct RecipeDetail: Codable, Equatable {
    public let id: String
    public let lines: [RecipeLine]
    public let steps: [RecipeStep]
}

public struct RenderedStep: Equatable {
    public let text: String
    public let timerMinutes: Int?
}

public struct RenderedRecipe: Equatable {
    public let title: String
    public let cuisine: String
    public let minutes: Int
    public let servings: Int
    public let ingredients: [String]
    public let steps: [RenderedStep]
}

enum Scale {
    private static let fractionUnits: Set<String> = ["tsp", "tbsp", "cup", "each"]
    private static let nice: [(value: Double, glyph: String)] = [
        (0.0, ""), (1.0 / 8.0, "⅛"), (1.0 / 4.0, "¼"), (1.0 / 3.0, "⅓"), (1.0 / 2.0, "½"),
        (2.0 / 3.0, "⅔"), (3.0 / 4.0, "¾"), (1.0, ""),
    ]

    /// Counted things read as whole items: "2 garlic cloves", "1½ lemons", never "2¼ garlic".
    static let wholeOnly: Set<String> = [
        "garlic", "egg", "green_onion", "jalapeno", "vegetable_bouillon", "chicken_bouillon",
        "flour_tortilla", "corn_tortilla", "burger_bun", "bread_loaf",
    ]
    static let countNoun: [String: (one: String, many: String)] = [
        "garlic": ("garlic clove", "garlic cloves"), "egg": ("egg", "eggs"),
        "green_onion": ("green onion", "green onions"), "jalapeno": ("jalapeño", "jalapeños"),
        "bell_pepper": ("bell pepper", "bell peppers"), "cucumber": ("cucumber", "cucumbers"),
        "lemon": ("lemon", "lemons"), "lime": ("lime", "limes"), "avocado": ("avocado", "avocados"),
        "romaine": ("romaine heart", "romaine hearts"),
        "vegetable_bouillon": ("vegetable bouillon cube", "vegetable bouillon cubes"),
        "chicken_bouillon": ("chicken bouillon cube", "chicken bouillon cubes"),
        "flour_tortilla": ("flour tortilla", "flour tortillas"), "corn_tortilla": ("corn tortilla", "corn tortillas"),
        "burger_bun": ("hamburger bun", "hamburger buns"),
        "bread_loaf": ("slice of sandwich bread", "slices of sandwich bread"),
    ]

    /// Whole items, or halves where half an item makes sense. Ties go down.
    static func niceCount(_ x: Double, wholeOnly: Bool) -> Double {
        if wholeOnly { return Double(max(1, Int((x + 0.5).rounded(.down)))) }
        let lo = (x * 2).rounded(.down) / 2
        let v = (x - lo) <= (lo + 0.5 - x) ? lo : lo + 0.5
        return max(0.5, v)
    }

    static func withGlyph(_ v: Double) -> String {
        let whole = Int(v)
        let frac = v - Double(whole)
        let glyph = frac == 0.25 ? "¼" : (frac == 0.5 ? "½" : (frac == 0.75 ? "¾" : ""))
        return (whole != 0 ? String(whole) : "") + glyph
    }

    /// "1½ tbsp olive oil", "2 garlic cloves": a quantity with its ingredient, the way a cook says it.
    static func describe(_ iid: String, _ qty: Double, _ unit: String, _ name: String) -> String {
        if unit == "each", let noun = countNoun[iid] {
            let v = niceCount(qty, wholeOnly: wholeOnly.contains(iid))
            return "\(withGlyph(v)) \(v <= 1 ? noun.one : noun.many)"
        }
        return "\(formatQty(qty, unit)) \(name.lowercased())"
    }

    static func niceNumber(_ x: Double, _ unit: String) -> String {
        if fractionUnits.contains(unit) {
            var whole = Int(x)
            let rest = x - Double(whole)
            var best = nice[0]
            for cand in nice.dropFirst() where abs(cand.value - rest) < abs(best.value - rest) { best = cand }
            var glyph = best.glyph
            if best.value == 1.0 { whole += 1; glyph = "" }
            else if whole == 0 && best.value == 0.0 { glyph = "⅛" }
            return (whole != 0 ? String(whole) : "") + glyph
        }
        if unit == "g" || unit == "ml" {
            let step: Double = x < 100 ? 5 : (x < 500 ? 10 : 25)
            let rounded = Int((x / step).rounded(.toNearestOrEven) * step)
            return String(max(Int(step), rounded))
        }
        if unit == "lb" || (unit == "oz" && x < 2) {
            return withGlyph(max(0.25, (x * 4).rounded(.toNearestOrEven) / 4))      // 1¼ lb, ½ lb
        }
        if unit == "oz" { return String(Int((x + 0.5).rounded(.down))) }              // 9 oz
        if unit == "kg" || unit == "l" { return String(format: "%g", pyRound(x, 1)) }
        return String(format: "%g", x)
    }

    static func formatQty(_ qty: Double, _ unit: String) -> String {
        let n = niceNumber(qty, unit)
        if unit == "each" { return n }
        let singular: Set<String> = ["1", "½", "⅓", "¼", "⅔", "¾", "⅛"]
        let plural = unit == "cup" && !singular.contains(n)
        return "\(n) \(unit)\(plural ? "s" : "")"
    }

    static func ingredientLine(_ line: RecipeLine, servingsFactor k: Double, name: String) -> String {
        var text = describe(line.ingredientId, line.qty * k, line.unit, name)
        if let prep = line.prep, !prep.isEmpty { text += ", \(prep)" }
        if line.optional { text += " (optional)" }
        return text
    }

    /// Replaces {{q:id}} with "1½ tbsp olive oil"-style text.
    static func renderStep(_ text: String, quantities: [String: (Double, String)], names: [String: String]) -> String {
        var out = ""
        var rest = Substring(text)
        while let open = rest.range(of: "{{q:") {
            out += rest[rest.startIndex..<open.lowerBound]
            let after = rest[open.upperBound...]
            guard let close = after.range(of: "}}") else { out += rest[open.lowerBound...]; rest = ""; break }
            let id = String(after[after.startIndex..<close.lowerBound])
            if let (qty, unit) = quantities[id] {
                let name = names[id] ?? id.replacingOccurrences(of: "_", with: " ")
                out += describe(id, qty, unit, name)
            } else {
                out += "{{q:\(id)}}"
            }
            rest = after[close.upperBound...]
        }
        out += rest
        return out
    }
}

extension Library {
    /// The recipe screen's content for a number of servings; nil if the bundle has no details for it.
    public func rendered(recipeId: String, servings: Int) -> RenderedRecipe? {
        guard let r = byId[recipeId], let d = details[recipeId] else { return nil }
        let k = Double(servings) / Double(r.servings)
        var quantities: [String: (Double, String)] = [:]
        var names: [String: String] = [:]
        for ln in d.lines {
            quantities[ln.ingredientId] = (ln.qty * k, ln.unit)
            names[ln.ingredientId] = catalog[ln.ingredientId]?.name
        }
        let ingredients = d.lines.map { Scale.ingredientLine($0, servingsFactor: k, name: names[$0.ingredientId] ?? $0.ingredientId) }
        let steps = d.steps.map { RenderedStep(text: Scale.renderStep($0.text, quantities: quantities, names: names.compactMapValues { $0 }),
                                              timerMinutes: $0.timerMinutes) }
        return RenderedRecipe(title: r.title, cuisine: r.cuisine, minutes: r.totalMinutes, servings: servings,
                              ingredients: ingredients, steps: steps)
    }
}
