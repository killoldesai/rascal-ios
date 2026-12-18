import Foundation

/// The answer lists shared by first-run onboarding and the Me edit screens, so they never drift apart.
enum HouseholdOptions {
    static let diets: [(id: String, label: String)] = [
        ("anything", "Anything"), ("vegetarian", "Vegetarian"), ("vegan", "Vegan"),
        ("pescatarian", "Pescatarian"), ("gluten_free", "Gluten-free"), ("dairy_free", "Dairy-free"),
    ]

    /// Planner allergen ids, as the recipe data uses them.
    static let allergies: [(id: String, label: String)] = [
        ("peanut", "Peanuts"), ("tree_nut", "Tree nuts"), ("milk", "Milk"), ("egg", "Eggs"),
        ("wheat", "Wheat"), ("soy", "Soy"), ("fish", "Fish"), ("shellfish", "Shellfish"), ("sesame", "Sesame"),
    ]

    /// Common "no thanks" ingredients (catalog ids).
    static let dislikes: [(id: String, label: String)] = [
        ("mushroom", "Mushrooms"), ("cilantro", "Cilantro"), ("olives", "Olives"), ("eggplant", "Eggplant"),
        ("tofu_firm", "Tofu"), ("kale", "Kale"), ("jalapeno", "Spicy peppers"), ("avocado", "Avocado"),
        ("bell_pepper", "Bell peppers"), ("canned_tuna", "Canned tuna"), ("shrimp", "Shrimp"),
        ("coconut_milk", "Coconut milk"), ("feta", "Feta"), ("bacon", "Bacon"),
    ]

    static let equipment: [(id: String, label: String)] = [
        ("stovetop", "Stovetop"), ("oven", "Oven"), ("microwave", "Microwave"),
        ("air_fryer", "Air fryer"), ("slow_cooker", "Slow cooker"), ("rice_cooker", "Rice cooker"),
    ]

    static let budgetPresets = [40, 70, 100, 150]
}
