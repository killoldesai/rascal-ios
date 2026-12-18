import SwiftUI

@main
struct RascalApp: App {
    @State private var store = PlanStore()
    @State private var entitlements = Entitlements()
    @State private var settings = AppSettings()

    var body: some Scene {
        WindowGroup {
            RootView(initial: store.plan == nil ? .welcome : .stash)
                .environment(store)
                .environment(entitlements)
                .environment(settings)
                .task { await entitlements.start() }
        }
    }
}

/// Welcome -> who's eating -> rules -> plan reveal. After that, home is the Stash.
struct RootView: View {
    enum Step: Equatable { case welcome, onboarding, household, rules, plan, stash, pantry, me, grocery, recipe(Int), cook(Int), receipt, receiptReveal, weekComplete }
    @State private var step: Step
    @State private var recipeBack: Step = .plan      // where a recipe's Back button returns to
    @State private var groceryBack: Step = .plan
    @State private var receiptBack: Step = .stash

    /// A saved week opens on the Stash; first launch starts at the welcome screen.
    init(initial: Step = .welcome) {
        _step = State(initialValue: initial)
    }

    @Environment(PlanStore.self) private var store
    @Environment(Entitlements.self) private var ent

    private func openRecipe(_ index: Int, from origin: Step) {
        guard let meals = store.plan?.meals, meals.indices.contains(index),
              ent.tryOpenRecipe(meals[index].recipeId) else { return }
        recipeBack = origin
        step = .recipe(index)
    }

    /// The week is over: record it, and (for a free user) the free first week is used up.
    private func finishWeek() {
        store.finishWeek()
        ent.markFreeWeekDone()
    }

    /// "Plan next week": free during the first week's life, Premium after it.
    private func planNextWeek() {
        guard ent.canPlanNewWeek() else { return }
        store.makePlan()
        step = .plan
    }

    private func openGrocery(from origin: Step) {
        guard ent.canUseGrocery() else { return }
        groceryBack = origin
        step = .grocery
    }

    var body: some View {
        @Bindable var ent = ent
        Group {
            switch step {
            case .welcome:
                WelcomeView { step = .onboarding }
            case .onboarding:
                OnboardingFlow(onBack: { step = .welcome }, onPlan: { step = .plan })
            case .household:
                HouseholdView(onNext: { step = .rules },
                              onBack: { step = store.plan == nil ? .welcome : .me })
            case .rules:
                RulesView(onBack: { step = .household }, onPlan: { step = .plan })
            case .me:
                MeView(onBack: { step = .stash },
                       onHousehold: { step = .household },
                       onRules: { step = .rules },
                       onStartOver: { store.startOver(); step = .welcome })
            case .plan:
                PlanView(onBack: { step = store.plan == nil ? .rules : .stash },
                         onGrocery: { openGrocery(from: .plan) },
                         onOpen: { openRecipe($0, from: .plan) })
            case .stash:
                StashView(onCook: { openRecipe($0, from: .stash) },
                          onWeek: { step = .plan },
                          onGrocery: { openGrocery(from: .stash) },
                          onPantry: { step = .pantry },
                          onReceipt: { receiptBack = .stash; step = .receipt },
                          onWeekComplete: { finishWeek(); step = .weekComplete },
                          onMe: { step = .me })
            case .pantry:
                PantryView { step = .stash }
            case .grocery:
                GroceryView { step = groceryBack }
            case .recipe(let index):
                RecipeView(index: index, onBack: { step = recipeBack }, onCook: { step = .cook(index) })
            case .cook(let index):
                CookView(index: index, onExit: { step = .recipe(index) }, onDone: {
                    if store.nextUp == nil { finishWeek(); step = .weekComplete } else { step = .stash }
                })
            case .receipt:
                ReceiptStartView(onBack: { step = receiptBack }, onDone: { step = .receiptReveal })
            case .receiptReveal:
                ReceiptRevealView { step = .stash }
            case .weekComplete:
                WeekCompleteView(onNextWeek: { planNextWeek() },
                                 onReceipt: { receiptBack = .weekComplete; step = .receipt },
                                 onHome: { step = .stash })
            }
        }
        .sheet(item: $ent.paywall) { reason in
            PaywallView(reason: reason)
        }
    }
}
