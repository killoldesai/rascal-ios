import SwiftUI
import RascalPlanner

/// First-run questions, one decision per screen: budget, who's eating, diet, allergies, then the optional extras.
/// The Me screen keeps editing answers through HouseholdView and RulesView; this flow is only for the first week.
struct OnboardingFlow: View {
    @Environment(PlanStore.self) private var store
    @Environment(Entitlements.self) private var ent
    @Environment(AppSettings.self) private var settings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var onBack: () -> Void
    var onPlan: () -> Void

    private enum Page: Int, CaseIterable { case budget, table, diet, allergies, extras }

    @State private var page: Page = .budget
    @State private var forward = true
    /// "None" on the allergy screen is an answer in its own right.
    @State private var noAllergies = false
    @State private var planning = false

    private var calm: Bool { reduceMotion || settings.calmMode }

    var body: some View {
        if planning {
            PlanReadyBeat()
        } else {
            VStack(spacing: 0) {
                header
                GeometryReader { geo in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            content
                            if let loop = mascotLoop {
                                Spacer(minLength: 16)
                                RascalAnimation(loop: loop, height: 190)
                                    .id(loop)
                                    .frame(maxWidth: .infinity)
                            }
                        }
                        .padding(.horizontal, 24)
                        .padding(.top, 10)
                        .padding(.bottom, 8)
                        .frame(maxWidth: .infinity, minHeight: geo.size.height, alignment: .topLeading)
                    }
                }
                .id(page)
                .transition(calm ? .opacity : .asymmetric(
                    insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                    removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)))
                nextBar
            }
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(background.ignoresSafeArea())
        }
    }

    // MARK: Look

    private var background: Color {
        switch page {
        case .budget: return Theme.sunshine
        case .table: return Theme.sky
        case .diet: return Theme.mint
        case .allergies: return Theme.grape
        case .extras: return Theme.teal
        }
    }

    private var foreground: Color { page == .allergies ? .white : Theme.ink }

    /// Rascal fills the empty space on the short screens and reacts a little to the answers.
    private var mascotLoop: String? {
        switch page {
        case .budget:
            let budget = store.household.budget ?? 70
            return budget <= 45 ? "shocked-receipt" : (budget >= 120 ? "happy-dance" : "idle")
        case .table: return "cooking"
        case .diet: return "belly-pat"
        case .allergies, .extras: return nil
        }
    }

    // MARK: Header and footer

    private var header: some View {
        HStack(spacing: 12) {
            Button("Back") { back() }
                .font(.rascal(17, .heavy))
                .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                .accessibilityIdentifier("onb.back")
            HStack(spacing: 6) {
                ForEach(Page.allCases, id: \.self) { p in
                    Capsule()
                        .fill(foreground.opacity(p.rawValue <= page.rawValue ? 1 : 0.3))
                        .frame(height: 8)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Step \(page.rawValue + 1) of \(Page.allCases.count)")
            .accessibilityIdentifier("onb.progress")
            ZStack {
                if page == .extras {
                    Button("Skip") { startPlanning() }
                        .accessibilityIdentifier("onb.skip")
                } else {
                    Text("Skip").hidden()
                }
            }
            .font(.rascal(17, .heavy))
            .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
        }
        .padding(.horizontal, 24)
        .padding(.top, 4)
    }

    private var canContinue: Bool {
        page != .allergies || noAllergies || !store.household.allergies.isEmpty
    }

    private var nextBar: some View {
        VStack(spacing: 6) {
            Button(page == .extras ? "Plan my week" : "Next") { next() }
                .buttonStyle(ChunkyButtonStyle(fill: page == .allergies ? .white : Theme.ink,
                                               text: page == .allergies ? Theme.ink : .white,
                                               shade: page == .allergies ? Theme.grapeShade : Color(hex: 0x0B0F1A)))
                .opacity(canContinue ? 1 : 0.5)
                .disabled(!canContinue)
                .accessibilityIdentifier("onb.next")
            Text(" ").font(.rascal(13, .semibold))
                .overlay {
                    if !canContinue {
                        Text("Pick what applies, or tap None")
                            .font(.rascal(13, .heavy))
                    }
                }
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    // MARK: Pages

    @ViewBuilder private var content: some View {
        switch page {
        case .budget: budgetPage
        case .table: tablePage
        case .diet: dietPage
        case .allergies: allergyPage
        case .extras: extrasPage
        }
    }

    private var budgetPage: some View {
        let budget = store.household.budget ?? 70
        return VStack(alignment: .leading, spacing: 18) {
            Text("What can dinners cost each week?")
                .font(.rascal(32))
                .accessibilityIdentifier("onb.budget.title")
            card {
                HStack {
                    Text("$\(Int(budget))")
                        .font(.rascal(64))
                        .contentTransition(.numericText())
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                        .accessibilityIdentifier("onb.budget.value")
                    Spacer()
                    Stepper("Weekly budget", value: budgetBinding, in: 20...300, step: 5)
                        .labelsHidden()
                        .accessibilityIdentifier("onb.budget.stepper")
                }
                HStack(spacing: 10) {
                    ForEach(HouseholdOptions.budgetPresets, id: \.self) { amount in
                        let on = Int(budget) == amount
                        Button { setBudget(Double(amount)) } label: {
                            Text("$\(amount)")
                                .font(.rascal(16, .heavy))
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(Capsule().fill(on ? Theme.ink : Theme.ink.opacity(0.08)))
                                .foregroundStyle(on ? .white : Theme.ink)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("onb.budget.preset.\(amount)")
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                Picker("Covers", selection: scopeBinding) {
                    Text("Dinners only").tag("dinners")
                    Text("All my food").tag("total")
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("onb.budget.scope")
            }
            Text("Rascal plans five dinners that fit this, and shows you the price before you shop.")
                .font(.rascal(15, .semibold))
        }
    }

    private var tablePage: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Who's at the table?")
                .font(.rascal(32))
                .accessibilityIdentifier("onb.table.title")
            card {
                stepperRow("Adults", value: adultsBinding, range: 1...6, id: "adults")
                Divider()
                stepperRow("Kids", value: kidsBinding, range: 0...6, id: "kids")
            }
            Text("Portions and prices scale with the number of people.")
                .font(.rascal(15, .semibold))
        }
    }

    private var dietPage: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("How do you eat?")
                .font(.rascal(32))
                .accessibilityIdentifier("onb.diet.title")
            FlowChips(items: HouseholdOptions.diets.map { $0.label },
                      selected: HouseholdOptions.diets.first { $0.id == store.household.diet }?.label ?? "",
                      idPrefix: "onb.diet") { label in
                if let d = HouseholdOptions.diets.first(where: { $0.label == label }) { store.household.diet = d.id }
            }
            Text("Pick the closest. You can change it later in Me.")
                .font(.rascal(15, .semibold))
        }
    }

    private var allergyPage: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Any allergies?")
                .font(.rascal(32))
                .accessibilityIdentifier("onb.allergy.title")
            Text("These are left out of every recipe.")
                .font(.rascal(16, .semibold))
                .foregroundStyle(.white.opacity(0.9))
            Button {
                noAllergies.toggle()
                if noAllergies { store.household.allergies = [] }
            } label: {
                HStack(spacing: 6) {
                    if noAllergies { Image(systemName: "checkmark").font(.system(size: 13, weight: .heavy)) }
                    Text("None").font(.rascal(16, .heavy))
                }
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Capsule().fill(noAllergies ? Theme.sunshine : .white))
                .foregroundStyle(Theme.ink)
            }
            .buttonStyle(.plain)
            .accessibilityValue(noAllergies ? "selected" : "not selected")
            .accessibilityIdentifier("onb.allergy.none")
            MultiChips(items: HouseholdOptions.allergies, selected: store.household.allergies, idPrefix: "onb.allergy") {
                toggle(&store.household.allergies, $0)
                noAllergies = false
            }
            Text("Rascal checks recipes against the allergens it tracks, but always read labels. Packaged foods change.")
                .font(.rascal(13, .semibold))
                .foregroundStyle(.white.opacity(0.85))
        }
    }

    private var extrasPage: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Make it yours")
                .font(.rascal(32))
                .accessibilityIdentifier("onb.extras.title")
            section("Rather skip", "Foods you don't like. Optional.") {
                MultiChips(items: HouseholdOptions.dislikes, selected: store.household.dislikes, idPrefix: "onb.dislike") {
                    toggle(&store.household.dislikes, $0)
                }
            }
            section("My kitchen", "Dinners only need what you pick.") {
                MultiChips(items: HouseholdOptions.equipment, selected: store.household.equipment, idPrefix: "onb.equip") {
                    toggle(&store.household.equipment, $0)
                }
            }
        }
    }

    // MARK: Actions

    private func next() {
        guard canContinue else { return }
        if page == .extras {
            startPlanning()
        } else if let to = Page(rawValue: page.rawValue + 1) {
            go(to, forward: true)
        }
    }

    private func back() {
        if let to = Page(rawValue: page.rawValue - 1) {
            go(to, forward: false)
        } else {
            onBack()
        }
    }

    private func go(_ to: Page, forward: Bool) {
        self.forward = forward
        if calm {
            page = to
        } else {
            withAnimation(.easeInOut(duration: 0.28)) { page = to }
        }
    }

    /// Plans the first week (free users: only while the first week is unused), shows a short beat, then the plan.
    private func startPlanning() {
        guard ent.canPlanNewWeek() else { return }
        store.makePlan()
        store.justPlanned = true
        planning = true
        let quick = calm || ProcessInfo.processInfo.arguments.contains("-still")
        Task {
            try? await Task.sleep(for: .milliseconds(quick ? 250 : 1200))
            onPlan()
        }
    }

    private func toggle(_ set: inout Set<String>, _ id: String) {
        if set.contains(id) { set.remove(id) } else { set.insert(id) }
    }

    private var budgetBinding: Binding<Double> {
        Binding(get: { store.household.budget ?? 70 }, set: { setBudget($0) })
    }

    private var adultsBinding: Binding<Int> {
        Binding(get: { store.household.adults }, set: { store.household.adults = $0 })
    }

    private var kidsBinding: Binding<Int> {
        Binding(get: { store.household.kids }, set: { store.household.kids = $0 })
    }

    private var scopeBinding: Binding<String> {
        Binding(get: { store.household.budgetScope }, set: { store.household.budgetScope = $0 })
    }

    private func setBudget(_ value: Double) {
        if calm {
            store.household.budget = value
        } else {
            withAnimation(.easeOut(duration: 0.2)) { store.household.budget = value }
        }
    }

    // MARK: Small pieces

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 16, content: content)
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.white))
            .foregroundStyle(Theme.ink)
    }

    private func stepperRow(_ title: String, value: Binding<Int>, range: ClosedRange<Int>, id: String) -> some View {
        HStack {
            Text(title).font(.rascal(22))
            Spacer()
            Text("\(value.wrappedValue)")
                .font(.rascal(26))
                .frame(minWidth: 30)
                .accessibilityIdentifier("onb.\(id)")
            Stepper(title, value: value, in: range).labelsHidden()
        }
    }

    private func section<Content: View>(_ title: String, _ note: String,
                                        @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.rascal(22))
            Text(note).font(.rascal(14, .semibold))
            content()
        }
    }
}

/// A short beat between the last answer and the plan. The week is already planned; this is only the pause.
private struct PlanReadyBeat: View {
    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            RascalAnimation(loop: "idle", height: 220)
            Text("Checking prices…")
                .font(.rascal(30))
                .accessibilityIdentifier("onb.beat")
            Text("Rascal is putting your week together.")
                .font(.rascal(17, .semibold))
            Spacer()
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.teal.ignoresSafeArea())
    }
}
