import Foundation

// MARK: - Data bundle (decoded from bundle.json, snake_case keys)

public struct Pack: Codable, Equatable {
    public let label: String
    public let qty: Double          // base units (g / ml / each)
    public let seedPrice: Double    // USD
    public let isDefault: Bool
}

public struct Ingredient: Codable, Equatable {
    public let id: String
    public let name: String
    public let category: String
    public let free: Bool
    public let packs: [Pack]

    /// USD per base unit from the default pack. Free ingredients (tap water) cost nothing.
    public var seedUnitPrice: Double {
        if free || packs.isEmpty { return 0 }
        let p = packs.first(where: { $0.isDefault }) ?? packs[0]
        return p.seedPrice / p.qty
    }
}

public struct PriceRow: Codable, Equatable {
    public let ingredientId: String
    public let region: String
    public let unitPrice: Double
    public let source: String
    public let confidence: String
}

public struct RecipeIngredient: Codable, Equatable {
    public let id: String
    public let qty: Double          // base units, for the recipe's own `servings`
    public let optional: Bool
}

public struct RecipeRecord: Codable {
    public let id: String
    public let title: String
    public let cuisine: String
    public let servings: Int
    public let totalMinutes: Int
    public let activeMinutes: Int
    public let difficulty: String
    public let cleanup: String
    public let equipment: [String]
    public let diets: [String]
    public let allergens: [String]
    public let leftoversOk: Bool
    public let protein: String
    public let ingredients: [RecipeIngredient]
}

public struct DataBundle: Codable {
    public let version: Int
    public let catalog: [Ingredient]
    public let prices: [PriceRow]
    public let recipes: [RecipeRecord]
    public let details: [RecipeDetail]?

    public static func decode(_ data: Data) throws -> DataBundle {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return try d.decode(DataBundle.self, from: data)
    }
}

// MARK: - Planner inputs

public struct Household: Codable, Equatable {
    public var adults: Int = 2
    public var kids: Int = 0
    public var budget: Double? = nil
    public var budgetScope: String = "dinners"      // "dinners" | "total"
    public var diet: String = "anything"
    public var allergies: Set<String> = []
    public var dislikes: Set<String> = []
    public var equipment: Set<String> = ["oven", "stovetop", "microwave"]
    public var dinners: Int = 5
    public var leftoversLunch: Bool = true
    public var region: String = "national"
    public var pantry: Set<String> = []
    public var assumeBasics: Bool = true
    public var maxMinutes: Int? = nil

    public init() {}

    /// What the planned dinners may cost; a total-food budget gives dinners their usual share.
    public var dinnerBudget: Double? {
        guard let b = budget else { return nil }
        return budgetScope == "total" ? b * Tuning.dinnerShare : b
    }

    public var portions: Double { Double(adults) + Tuning.portionKid * Double(kids) }

    public func owned() -> Set<String> {
        assumeBasics ? pantry.union(Tuning.basics) : pantry
    }
}

// MARK: - Planner outputs

public struct PackCount: Equatable {
    public let label: String
    public let count: Int
}

public struct GroceryLine {
    public let ingredientId: String
    public let name: String
    public let category: String
    public let need: Double
    public let packs: [PackCount]
    public let leftover: Double
    public let registerMid: Double
    public let weekMid: Double
    public let weekLow: Double
    public let weekHigh: Double
    public let source: String
    public let confidence: String
    public let owned: Bool
    public let assumed: Bool
    public let shelfStable: Bool
    public let usedIn: [String]
}

public struct PlanMeal {
    public let recipeId: String
    public let title: String
    public let cuisine: String
    public let protein: String
    public let minutes: Int
    public let servings: Int
    public let cost: Double
    public var locked: Bool

    public init(recipeId: String, title: String, cuisine: String, protein: String, minutes: Int,
                servings: Int, cost: Double, locked: Bool) {
        self.recipeId = recipeId; self.title = title; self.cuisine = cuisine; self.protein = protein
        self.minutes = minutes; self.servings = servings; self.cost = cost; self.locked = locked
    }
}

public struct Alternatives {
    public var cheapestWeek: Double? = nil
    public var dinnersThatFit: Int? = nil
    public var dinnersThatFitCost: Double? = nil
}

public struct Plan {
    public var meals: [PlanMeal]
    public var lines: [GroceryLine]
    public var weekLow: Double
    public var weekMid: Double
    public var weekHigh: Double
    public var registerTotal: Double
    public var stockUp: Double
    public var budget: Double?
    public var status: String                       // ok | over_budget | not_enough_recipes
    public var note: String = ""
    public var alternatives: Alternatives = Alternatives()
}

public struct SwapOption {
    public let recipeId: String
    public let title: String
    public let cuisine: String
    public let minutes: Int
    public let newWeekCost: Double
    public let costChange: Double
    public let sharesWith: [String]
}

// MARK: - Tuning (keep identical to planner.py)

enum Tuning {
    static let range: [String: (Double, Double)] = [
        "seed_estimate": (0.85, 1.25), "bls": (0.88, 1.15), "retailer": (0.90, 1.10), "receipt": (0.93, 1.07),
    ]
    static let shelfStable: Set<String> = ["spices", "oils", "sauces", "baking", "pantry", "grains", "canned", "frozen"]
    static let minShelfShare = 0.10
    static let keepsWell: Set<String> = [
        "yellow_onion", "red_onion", "garlic", "russet_potato", "baby_potato", "sweet_potato",
        "carrot", "green_cabbage", "butternut_squash", "beet", "canned_tuna",
    ]
    static let freezerCategories: Set<String> = ["meat", "seafood"]
    static let freezerMinShare = 0.5
    static let basics: Set<String> = ["salt", "black_pepper", "garlic_powder", "vegetable_oil", "olive_oil", "sugar", "flour"]

    static let stockUpWeight = 0.30
    static let budgetPenalty = 100.0
    static let slackCostWeight = 0.35
    static let comfortZone = 0.90
    static let comfortPenalty = 3.0
    static let cuisineRepeat = 1.5
    static let proteinRepeat = 2.5
    static let leftoverMiss = 1.0
    static let hardRecipe = 1.0
    static let jitter = 0.8
    static let lunchFactor = 1.5
    static let portionKid = 0.5
    static let dinnerShare = 0.58
}
