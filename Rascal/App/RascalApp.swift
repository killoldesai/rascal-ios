import SwiftUI

@main
struct RascalApp: App {
    @State private var store = PlanStore()
    @State private var entitlements = Entitlements()

    var body: some Scene {
        WindowGroup {
            RootView(initial: store.plan == nil ? .welcome : .plan)
                .environment(store)
                .environment(entitlements)
                .task { await entitlements.start() }
        }
    }
}

/// Welcome -> who's eating -> rules (allergies, kitchen) -> this week's plan.
struct RootView: View {
    enum Step: Equatable { case welcome, household, rules, plan, grocery, recipe(Int) }
    @State private var step: Step

    /// A saved week opens straight on the plan; first launch starts at the welcome screen.
    init(initial: Step = .welcome) {
        _step = State(initialValue: initial)
    }

    @Environment(PlanStore.self) private var store
    @Environment(Entitlements.self) private var ent

    var body: some View {
        @Bindable var ent = ent
        Group {
            switch step {
            case .welcome:
                WelcomeView { step = .household }
            case .household:
                HouseholdView { step = .rules }
            case .rules:
                RulesView(onBack: { step = .household }, onPlan: { step = .plan })
            case .plan:
                PlanView(onBack: { step = .rules },
                         onGrocery: { if ent.canUseGrocery() { step = .grocery } },
                         onOpen: { index in
                             if let meals = store.plan?.meals, meals.indices.contains(index),
                                ent.tryOpenRecipe(meals[index].recipeId) {
                                 step = .recipe(index)
                             }
                         })
            case .grocery:
                GroceryView { step = .plan }
            case .recipe(let index):
                RecipeView(index: index) { step = .plan }
            }
        }
        .sheet(item: $ent.paywall) { reason in
            PaywallView(reason: reason)
        }
    }
}
