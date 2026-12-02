import SwiftUI
import RascalPlanner

/// One dinner: what to buy for the servings the plan cooks, and the steps.
struct RecipeView: View {
    @Environment(PlanStore.self) private var store
    let index: Int
    var onBack: () -> Void
    var onCook: () -> Void

    @State private var done: Set<Int> = []

    private var meal: PlanMeal? {
        guard let plan = store.plan, plan.meals.indices.contains(index) else { return nil }
        return plan.meals[index]
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if let meal, let recipe = store.rendered(meal) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        titleBlock(recipe, meal)
                        ingredientsCard(recipe)
                        stepsCard(recipe)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
                }
                Button("Start cooking", action: onCook)
                    .buttonStyle(ChunkyButtonStyle(fill: Theme.ink, text: .white, shade: Color(hex: 0x0B0F1A)))
                    .padding(.horizontal, 24)
                    .padding(.bottom, 12)
                    .accessibilityIdentifier("recipe.cook")
            } else {
                Text("This recipe's steps aren't in the app data yet.")
                    .font(.rascal(17, .semibold))
                    .padding(24)
                Spacer()
            }
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.coral.ignoresSafeArea())
    }

    private var header: some View {
        HStack {
            Button("Back", action: onBack).font(.rascal(17, .heavy))
                .accessibilityIdentifier("recipe.back")
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private func titleBlock(_ r: RenderedRecipe, _ meal: PlanMeal) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(r.title)
                .font(.rascal(28))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("recipe.title")
            HStack(spacing: 8) {
                chip("\(r.minutes) min")
                chip(servingsLabel(r))
                chip("$\(String(format: "%.2f", meal.cost)) this week")
            }
            Text(r.cuisine)
                .font(.rascal(15, .semibold))
        }
    }

    /// "Dinner for 2 + lunch" when the plan cooks extra for leftovers, otherwise "Serves N".
    private func servingsLabel(_ r: RenderedRecipe) -> String {
        let dinnerFor = Int(store.household.portions.rounded(.up))
        return r.servings > dinnerFor ? "Dinner for \(dinnerFor) + lunch" : "Serves \(r.servings)"
    }

    private func chip(_ text: String) -> some View {
        Text(text)
            .font(.rascal(14, .heavy))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(.white))
    }

    private func card<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.rascal(22))
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.white))
    }

    private func ingredientsCard(_ r: RenderedRecipe) -> some View {
        card("Ingredients") {
            ForEach(Array(r.ingredients.enumerated()), id: \.offset) { i, line in
                if i > 0 { Divider() }
                Text(line)
                    .font(.rascal(16, .semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityIdentifier("recipe.ingredients")
    }

    private func stepsCard(_ r: RenderedRecipe) -> some View {
        card("Steps") {
            ForEach(Array(r.steps.enumerated()), id: \.offset) { i, step in
                Button {
                    if done.contains(i) { done.remove(i) } else { done.insert(i) }
                } label: {
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(i + 1)")
                            .font(.rascal(16, .heavy))
                            .foregroundStyle(done.contains(i) ? .white : Theme.ink)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(done.contains(i) ? Theme.mintShade : Theme.sunshine))
                        VStack(alignment: .leading, spacing: 6) {
                            Text(step.text)
                                .font(.rascal(16, .semibold))
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            if let m = step.timerMinutes {
                                Label("\(m) min", systemImage: "timer")
                                    .font(.rascal(13, .heavy))
                                    .foregroundStyle(Theme.inkSoft)
                            }
                        }
                        .opacity(done.contains(i) ? 0.5 : 1)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("recipe.step.\(i)")
            }
        }
    }
}
