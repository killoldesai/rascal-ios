import SwiftUI

@main
struct RascalApp: App {
    @State private var store = PlanStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
        }
    }
}

/// Welcome -> household questions -> this week's plan.
struct RootView: View {
    enum Step { case welcome, household, plan, grocery }
    @State private var step: Step = .welcome

    var body: some View {
        switch step {
        case .welcome:
            WelcomeView { step = .household }
        case .household:
            HouseholdView { step = .plan }
        case .plan:
            PlanView(onBack: { step = .household }, onGrocery: { step = .grocery })
        case .grocery:
            GroceryView { step = .plan }
        }
    }
}
