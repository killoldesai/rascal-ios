import SwiftUI
import RascalPlanner

/// This week's dinners, priced as a range, with lock + reshuffle.
struct PlanView: View {
    @Environment(PlanStore.self) private var store
    @Environment(Entitlements.self) private var ent
    var onBack: () -> Void
    var onGrocery: () -> Void
    var onOpen: (Int) -> Void
    @State private var swapTarget: SwapTarget?

    private let days = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

    var body: some View {
        VStack(spacing: 0) {
            header
            if let plan = store.plan, plan.meals.isEmpty {
                emptyState(plan)
            } else if let plan = store.plan {
                ScrollView {
                    VStack(spacing: 12) {
                        summary(plan)
                        ForEach(Array(plan.meals.enumerated()), id: \.offset) { index, meal in
                            mealRow(index, meal)
                        }
                        if !plan.note.isEmpty {
                            Text(plan.note)
                                .font(.rascal(16, .semibold))
                                .multilineTextAlignment(.center)
                                .padding(.top, 6)
                                .accessibilityIdentifier("plan.note")
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
                }
                VStack(spacing: 12) {
                    Button("Grocery list", action: onGrocery)
                        .buttonStyle(ChunkyButtonStyle(fill: Theme.mint, shade: Theme.mintShade))
                        .accessibilityIdentifier("plan.grocery")
                    Button("Reshuffle the unlocked") { store.reshuffle() }
                        .buttonStyle(ChunkyButtonStyle(shade: Theme.grapeShade))
                        .accessibilityIdentifier("plan.reshuffle")
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
            } else if let err = store.loadError {
                Text(err).padding(24)
            }
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.sky.ignoresSafeArea())
        .sheet(item: $swapTarget) { target in
            SwapSheet(index: target.id)
        }
    }

    /// Nothing fits the rules (a long allergy list plus a tiny kitchen, say): say so and offer a way out.
    private func emptyState(_ plan: Plan) -> some View {
        VStack(spacing: 16) {
            Spacer()
            RascalAnimation(loop: "napping", height: 150)
            Text("No dinners fit yet")
                .font(.rascal(28))
                .accessibilityIdentifier("plan.empty")
            Text(plan.note.isEmpty ? "Try relaxing a food or adding a kitchen tool." : plan.note)
                .font(.rascal(17, .semibold))
                .multilineTextAlignment(.center)
            Button("Change my answers", action: onBack)
                .buttonStyle(ChunkyButtonStyle(shade: Theme.skyShade))
                .accessibilityIdentifier("plan.change")
            Spacer()
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var header: some View {
        HStack {
            Button("Back", action: onBack).font(.rascal(17, .heavy))
            Spacer()
            Text("Your week")
                .font(.rascal(26))
                .accessibilityIdentifier("plan.title")
            Spacer()
            Text("Back").font(.rascal(17, .heavy)).hidden()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private func summary(_ plan: Plan) -> some View {
        VStack(spacing: 4) {
            Text("$\(Int(plan.weekLow.rounded()))–$\(Int(plan.weekHigh.rounded()))")
                .font(.rascal(40))
                .accessibilityIdentifier("plan.cost")
            Text(plan.status == "ok"
                 ? "Fits your $\(Int(plan.budget ?? 0)) dinner budget"
                 : "Over your $\(Int(plan.budget ?? 0)) dinner budget")
                .font(.rascal(16, .semibold))
            Text("Shop once: $\(Int(plan.registerTotal.rounded())) at the register, "
                 + "$\(Int(plan.stockUp.rounded())) of it is stock-up")
                .font(.rascal(14, .semibold))
                .foregroundStyle(Theme.inkSoft)
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.white))
    }

    private func mealRow(_ index: Int, _ meal: PlanMeal) -> some View {
        HStack(spacing: 12) {
            Group {
                if store.cooked.contains(meal.recipeId) {
                    Image(systemName: "checkmark").font(.system(size: 17, weight: .heavy))
                } else {
                    Text(days[index % days.count]).font(.rascal(15, .heavy))
                }
            }
            .frame(width: 44, height: 44)
            .background(Circle().fill(store.cooked.contains(meal.recipeId) ? Theme.mint : Theme.sunshine))
            Button { onOpen(index) } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(meal.title).font(.rascal(17)).lineLimit(2).multilineTextAlignment(.leading)
                        Text("\(meal.cuisine) · \(meal.minutes) min · $\(String(format: "%.2f", meal.cost))")
                            .font(.rascal(13, .semibold))
                            .foregroundStyle(Theme.inkSoft)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("plan.open.\(index)")
            Button { if ent.canSwap() { swapTarget = SwapTarget(id: index) } } label: {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.system(size: 17, weight: .bold))
                    .frame(width: 40, height: 44)
            }
            .accessibilityLabel("Swap \(meal.title)")
            .accessibilityIdentifier("plan.swap.\(index)")
            Button { store.toggleLock(index) } label: {
                Image(systemName: meal.locked ? "lock.fill" : "lock.open")
                    .font(.system(size: 18, weight: .bold))
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(meal.locked ? "Unlock \(meal.title)" : "Lock \(meal.title)")
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.white))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("plan.meal.\(index)")
    }
}
