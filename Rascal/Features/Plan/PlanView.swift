import SwiftUI
import RascalPlanner

/// This week's dinners, priced as a range against the budget, with swap, lock and reshuffle.
struct PlanView: View {
    @Environment(PlanStore.self) private var store
    @Environment(Entitlements.self) private var ent
    @Environment(AppSettings.self) private var settings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var onBack: () -> Void
    var onGrocery: () -> Void
    var onOpen: (Int) -> Void
    @State private var swapTarget: SwapTarget?
    /// The first plan after onboarding counts up from $0 once; every other time the numbers are simply there.
    @State private var revealed = false

    private let days = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

    private var animated: Bool { !(reduceMotion || settings.calmMode) }

    var body: some View {
        VStack(spacing: 0) {
            header
            if let plan = store.plan, plan.meals.isEmpty {
                emptyState(plan)
            } else if let plan = store.plan {
                ScrollView {
                    VStack(spacing: 12) {
                        summary(plan)
                        if !settings.planHintSeen { hint }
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
                if let undo = store.swapUndo {
                    swapToast(undo)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .padding(.top, 6)
                        .padding(.bottom, 10)
                }
                VStack(spacing: 12) {
                    Button("Grocery list", action: onGrocery)
                        .buttonStyle(ChunkyButtonStyle(fill: Theme.mint, shade: Theme.mintShade))
                        .accessibilityIdentifier("plan.grocery")
                    Button("Reshuffle the unlocked") { if ent.canPlanNewWeek() { store.reshuffle() } }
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
        .animation(animated ? .easeOut(duration: 0.25) : nil, value: store.swapUndo)
        .sensoryFeedback(trigger: store.swapUndo) { _, new in new != nil ? .success : nil }
        .sheet(item: $swapTarget) { target in
            SwapSheet(index: target.id)
        }
        .onAppear {
            guard store.justPlanned else { return }
            if animated {
                withAnimation(.easeOut(duration: 1.0).delay(0.2)) { revealed = true; store.justPlanned = false }
            } else {
                revealed = true
                store.justPlanned = false
            }
        }
        .onDisappear { store.clearSwapUndo() }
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
        let meter = BudgetMeter(low: plan.weekLow, mid: plan.weekMid, high: plan.weekHigh, budget: plan.budget)
        return VStack(spacing: 2) {
            let holdBack = store.justPlanned && !revealed
            Text("$\(holdBack ? 0 : Int(plan.weekLow.rounded()))–$\(holdBack ? 0 : Int(plan.weekHigh.rounded()))")
                .font(.rascal(40))
                .contentTransition(.numericText())
                .accessibilityIdentifier("plan.cost")
            if let meter {
                BudgetMeterView(meter: meter, budget: plan.budget ?? 0, animated: animated)
                    .padding(.top, 2)
                    .padding(.bottom, 2)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(meter.spokenSummary(low: plan.weekLow, high: plan.weekHigh))
                    .accessibilityIdentifier("plan.meter")
            }
            Text("Shop once: $\(Int(plan.registerTotal.rounded())) at the register ($\(Int(plan.stockUp.rounded())) stock-up)")
                .font(.rascal(14, .semibold))
                .foregroundStyle(Theme.inkSoft)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.white))
    }

    /// Shown once: what the arrows and the lock do.
    private var hint: some View {
        HStack(alignment: .top, spacing: 10) {
            Text("Tap the arrows to swap a dinner. Lock one to keep it when you reshuffle.")
                .font(.rascal(14, .semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Got it") { settings.markPlanHintSeen() }
                .font(.rascal(14, .heavy))
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityIdentifier("plan.hint.dismiss")
        }
        .padding(.leading, 14)
        .padding(.trailing, 6)
        .padding(.vertical, 2)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.white.opacity(0.85)))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("plan.hint")
    }

    private func mealRow(_ index: Int, _ meal: PlanMeal) -> some View {
        let isCooked = store.cooked.contains(meal.recipeId)
        let isNext = store.nextUp?.index == index
        return HStack(spacing: 12) {
            Group {
                if isCooked {
                    Image(systemName: "checkmark").font(.system(size: 17, weight: .heavy))
                } else {
                    Text(days[index % days.count]).font(.rascal(15, .heavy))
                }
            }
            .frame(width: 44, height: 44)
            .background(Circle().fill(isCooked ? Theme.mint : Theme.sunshine))
            .overlay(Circle().stroke(Theme.grape, lineWidth: isNext ? 3 : 0))
            VStack(alignment: .leading, spacing: 4) {
                if isNext || meal.locked {
                    HStack(spacing: 6) {
                        if isNext { RowTag(text: "Up next", icon: nil, fill: Theme.grape, ink: .white) }
                        if meal.locked { RowTag(text: "Kept", icon: "lock.fill", fill: Theme.lilac, ink: Theme.ink) }
                    }
                    .accessibilityHidden(true)
                }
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
                .accessibilityValue(isNext ? "Up next" : "")
                .accessibilityIdentifier("plan.open.\(index)")
            }
            Button { if ent.canSwap() { swapTarget = SwapTarget(id: index) } } label: {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.system(size: 17, weight: .bold))
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Swap \(meal.title)")
            .accessibilityIdentifier("plan.swap.\(index)")
            Button { store.toggleLock(index) } label: {
                Image(systemName: meal.locked ? "lock.fill" : "lock.open")
                    .font(.system(size: 18, weight: .bold))
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(meal.locked ? "Unlock \(meal.title)" : "Lock \(meal.title)")
            .accessibilityIdentifier("plan.lock.\(index)")
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.white))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .stroke(Theme.grape, lineWidth: meal.locked ? 2.5 : 0))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("plan.meal.\(index)")
    }

    /// After a swap: what changed, and a few seconds to take it back.
    private func swapToast(_ undo: SwapUndo) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Swapped to \(undo.title)")
                    .font(.rascal(15, .heavy))
                    .lineLimit(1)
                Text(undo.changeText)
                    .font(.rascal(13, .semibold))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button("Undo") {
                store.undoSwap()
                ent.refundSwap()
            }
            .font(.rascal(16, .heavy))
            .foregroundStyle(Theme.sunshine)
            .frame(minWidth: 52, minHeight: 44)
            .accessibilityIdentifier("plan.undo")
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .padding(.vertical, 6)
        .foregroundStyle(.white)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.ink))
        .padding(.horizontal, 24)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("plan.toast")
        .task(id: undo.id) {
            AccessibilityNotification.Announcement("Swapped to \(undo.title). \(undo.changeText). Undo is available.").post()
            // UI tests on slow CI runners pass -long-toast so Undo is still there when they look for it.
            let seconds = ProcessInfo.processInfo.arguments.contains("-long-toast") ? 25 : 5
            try? await Task.sleep(for: .seconds(seconds))
            if store.swapUndo?.id == undo.id { store.clearSwapUndo() }
        }
    }
}

/// A small label on a meal row ("Up next", "Kept").
private struct RowTag: View {
    let text: String
    let icon: String?
    let fill: Color
    let ink: Color

    var body: some View {
        HStack(spacing: 3) {
            if let icon { Image(systemName: icon).font(.system(size: 9, weight: .heavy)) }
            Text(text).font(.rascal(11, .heavy))
        }
        .foregroundStyle(ink)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Capsule().fill(fill))
    }
}

/// The budget meter: a track up to the budget, a band for the week's cost range, a tick at the middle estimate.
private struct BudgetMeterView: View {
    let meter: BudgetMeter
    let budget: Double
    let animated: Bool
    @State private var grown = false

    private var fill: Color {
        switch meter.state {
        case .under: return Theme.mint
        case .close: return Theme.sunshine
        case .over: return Theme.coral
        }
    }

    var body: some View {
        let g: CGFloat = (grown || !animated) ? 1 : 0
        VStack(spacing: 6) {
            GeometryReader { geo in
                let w = geo.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.ink.opacity(0.08))
                    Capsule().fill(fill)
                        .frame(width: max(10, w * CGFloat(meter.bandEnd - meter.bandStart)) * g)
                        .offset(x: w * CGFloat(meter.bandStart))
                    Capsule().fill(Theme.ink)
                        .frame(width: 3, height: 22)
                        .offset(x: w * CGFloat(meter.midMark) - 1.5)
                        .opacity(g)
                    Rectangle().fill(Theme.ink.opacity(0.55))
                        .frame(width: 2, height: 22)
                        .offset(x: w * CGFloat(meter.budgetMark) - 1)
                }
            }
            .frame(height: 22)
            GeometryReader { geo in
                let w = geo.size.width
                ZStack(alignment: .leading) {
                    if meter.budgetMark > 0.45 {
                        Text("$0").frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Text("$\(Int(budget.rounded())) budget")
                        .frame(width: max(0, w * CGFloat(meter.budgetMark)), alignment: .trailing)
                }
                .font(.rascal(12, .heavy))
                .foregroundStyle(Theme.inkSoft)
            }
            .frame(height: 15)
            Text(meter.headline)
                .font(.rascal(16, .heavy))
                .multilineTextAlignment(.center)
        }
        .onAppear {
            guard animated else { grown = true; return }
            withAnimation(.spring(response: 0.7, dampingFraction: 0.8).delay(0.15)) { grown = true }
        }
        .animation(animated ? .spring(response: 0.5, dampingFraction: 0.85) : nil, value: meter)
    }
}
