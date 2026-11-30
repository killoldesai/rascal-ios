import SwiftUI

@main
struct RascalApp: App {
    @State private var store = PlanStore()

    var body: some Scene {
        WindowGroup {
            RootView(initial: store.plan == nil ? .welcome : .plan)
                .environment(store)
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

    var body: some View {
        switch step {
        case .welcome:
            WelcomeView { step = .household }
        case .household:
            HouseholdView { step = .rules }
        case .rules:
            RulesView(onBack: { step = .household }, onPlan: { step = .plan })
        case .plan:
            PlanView(onBack: { step = .rules }, onGrocery: { step = .grocery }, onOpen: { step = .recipe($0) })
        case .grocery:
            GroceryView { step = .plan }
        case .recipe(let index):
            RecipeView(index: index) { step = .plan }
        }
    }
}
