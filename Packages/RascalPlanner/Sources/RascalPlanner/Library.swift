import Foundation

/// A recipe as the planner sees it.
public final class PlanRecipe {
    public let id: String
    public let title: String
    public let cuisine: String
    public let servings: Int
    public let totalMinutes: Int
    public let difficulty: String
    public let equipment: Set<String>
    public let diets: Set<String>
    public let allergens: Set<String>
    public let ingredients: [RecipeIngredient]
    public let leftoversOk: Bool
    public let protein: String
    /// The dish, whatever its version: variants of a recipe share its title.
    public let family: String

    init(_ r: RecipeRecord) {
        id = r.id; title = r.title; cuisine = r.cuisine; servings = r.servings
        totalMinutes = r.totalMinutes; difficulty = r.difficulty
        equipment = Set(r.equipment); diets = Set(r.diets); allergens = Set(r.allergens)
        ingredients = r.ingredients; leftoversOk = r.leftoversOk; protein = r.protein
        family = PlanRecipe.normalize(r.title)
    }

    /// Python: re.sub(r"[^a-z0-9]+", " ", title.lower()).strip()
    static func normalize(_ title: String) -> String {
        var out = ""
        var pendingSpace = false
        for u in title.lowercased().unicodeScalars {
            let isKeep = (u.value >= 97 && u.value <= 122) || (u.value >= 48 && u.value <= 57)
            if isKeep {
                if pendingSpace && !out.isEmpty { out.append(" ") }
                pendingSpace = false
                out.unicodeScalars.append(u)
            } else {
                pendingSpace = true
            }
        }
        return out
    }
}

/// Unit prices by (ingredient, region): region price, then national price, then the seed estimate.
public struct PriceBook {
    struct Key: Hashable { let ingredient: String; let region: String }
    let rows: [Key: PriceRow]

    public init(rows: [PriceRow]) {
        var d: [Key: PriceRow] = [:]
        for r in rows { d[Key(ingredient: r.ingredientId, region: r.region)] = r }
        self.rows = d
    }

    public static let empty = PriceBook(rows: [])

    func lookup(_ ingredient: Ingredient, region: String) -> (price: Double, source: String, confidence: String) {
        for reg in [region, "national"] {
            if let hit = rows[Key(ingredient: ingredient.id, region: reg)], hit.source != "seed_estimate" {
                return (hit.unitPrice, hit.source, hit.confidence)
            }
        }
        return (ingredient.seedUnitPrice, "seed_estimate", "low")
    }
}

public final class Library {
    public let recipes: [PlanRecipe]
    public let byId: [String: PlanRecipe]
    public let catalog: [String: Ingredient]
    public let prices: PriceBook
    public let details: [String: RecipeDetail]

    public init(bundle: DataBundle) {
        recipes = bundle.recipes.map(PlanRecipe.init)
        var m: [String: PlanRecipe] = [:]
        for r in recipes { m[r.id] = r }
        byId = m
        var c: [String: Ingredient] = [:]
        for i in bundle.catalog { c[i.id] = i }
        catalog = c
        prices = PriceBook(rows: bundle.prices)
        var dd: [String: RecipeDetail] = [:]
        for d in bundle.details ?? [] { dd[d.id] = d }
        details = dd
    }

    public var count: Int { recipes.count }

    /// Hard filters: allergies, diet, dislikes, kitchen and time. Nothing here is negotiable.
    public func eligible(_ h: Household, exclude: Set<String> = []) -> [PlanRecipe] {
        recipes.filter { r in
            if exclude.contains(r.id) { return false }
            if !r.allergens.isDisjoint(with: h.allergies) { return false }
            if h.diet != "anything" && !r.diets.contains(h.diet) { return false }
            if r.ingredients.contains(where: { h.dislikes.contains($0.id) }) { return false }
            if !r.equipment.isSubset(of: h.equipment) { return false }
            if let mm = h.maxMinutes, mm != 0, r.totalMinutes > mm { return false }
            return true
        }
    }
}
