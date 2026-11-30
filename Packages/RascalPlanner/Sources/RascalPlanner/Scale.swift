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
        if unit == "kg" || unit == "l" || unit == "lb" || unit == "oz" {
            let v = (unit == "lb" || unit == "oz") ? (x * 4).rounded(.toNearestOrEven) / 4 : pyRound(x, 1)
            return String(format: "%g", v)
        }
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
        var text = "\(formatQty(line.qty * k, line.unit)) \(name.lowercased())"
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
                let name = (names[id] ?? id.replacingOccurrences(of: "_", with: " ")).lowercased()
                out += "\(formatQty(qty, unit)) \(name)"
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
