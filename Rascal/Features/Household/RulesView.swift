import SwiftUI
import RascalPlanner

/// Hard rules for the week: what must never appear, what they'd rather skip, and what the kitchen can do.
struct RulesView: View {
    @Environment(PlanStore.self) private var store
    @Environment(Entitlements.self) private var ent
    var onBack: () -> Void
    var onPlan: () -> Void

    /// Planner allergen ids, as the recipe data uses them.
    private let allergies: [(id: String, label: String)] = [
        ("peanut", "Peanuts"), ("tree_nut", "Tree nuts"), ("milk", "Milk"), ("egg", "Eggs"),
        ("wheat", "Wheat"), ("soy", "Soy"), ("fish", "Fish"), ("shellfish", "Shellfish"), ("sesame", "Sesame"),
    ]

    /// Common "no thanks" ingredients (catalog ids).
    private let dislikes: [(id: String, label: String)] = [
        ("mushroom", "Mushrooms"), ("cilantro", "Cilantro"), ("olives", "Olives"), ("eggplant", "Eggplant"),
        ("tofu_firm", "Tofu"), ("kale", "Kale"), ("jalapeno", "Spicy peppers"), ("avocado", "Avocado"),
        ("bell_pepper", "Bell peppers"), ("canned_tuna", "Canned tuna"), ("shrimp", "Shrimp"),
        ("coconut_milk", "Coconut milk"), ("feta", "Feta"), ("bacon", "Bacon"),
    ]

    private let equipment: [(id: String, label: String)] = [
        ("stovetop", "Stovetop"), ("oven", "Oven"), ("microwave", "Microwave"),
        ("air_fryer", "Air fryer"), ("slow_cooker", "Slow cooker"), ("rice_cooker", "Rice cooker"),
    ]

    var body: some View {
        @Bindable var store = store
        VStack(spacing: 0) {
            HStack {
                Button("Back", action: onBack).font(.rascal(17, .heavy))
                    .accessibilityIdentifier("rules.back")
                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 14)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Any rules?")
                        .font(.rascal(32))
                        .accessibilityIdentifier("rules.title")

                    section("Never in my kitchen", "Allergies. These are left out of every recipe.") {
                        MultiChips(items: allergies, selected: store.household.allergies, idPrefix: "rules.allergy") {
                            toggle(&store.household.allergies, $0)
                        }
                    }

                    section("Rather skip", "Foods you don't like.") {
                        MultiChips(items: dislikes, selected: store.household.dislikes, idPrefix: "rules.dislike") {
                            toggle(&store.household.dislikes, $0)
                        }
                    }

                    section("My kitchen", "Dinners only need what you pick.") {
                        MultiChips(items: equipment, selected: store.household.equipment, idPrefix: "rules.equip") {
                            toggle(&store.household.equipment, $0)
                        }
                    }

                    Text("Rascal checks recipes against the allergens it tracks, but always read labels. "
                         + "Packaged foods change.")
                        .font(.rascal(13, .semibold))
                        .foregroundStyle(.white.opacity(0.85))

                    Button("Plan my week") {
                        guard ent.canPlanNewWeek() else { return }      // after the free first week this asks for Premium
                        store.makePlan()
                        onPlan()
                    }
                    .buttonStyle(ChunkyButtonStyle(shade: Theme.grapeShade))
                    .accessibilityIdentifier("rules.plan")
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.grape.ignoresSafeArea())
    }

    private func toggle(_ set: inout Set<String>, _ id: String) {
        if set.contains(id) { set.remove(id) } else { set.insert(id) }
    }

    private func section<Content: View>(_ title: String, _ note: String,
                                        @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.rascal(22))
            Text(note).font(.rascal(14, .semibold)).foregroundStyle(.white.opacity(0.85))
            content()
        }
    }
}

/// Wrapping chips where any number can be on.
struct MultiChips: View {
    let items: [(id: String, label: String)]
    let selected: Set<String>
    let idPrefix: String
    let onToggle: (String) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 10)], alignment: .leading, spacing: 10) {
            ForEach(items, id: \.id) { item in
                let on = selected.contains(item.id)
                Button { onToggle(item.id) } label: {
                    HStack(spacing: 6) {
                        if on { Image(systemName: "checkmark").font(.system(size: 13, weight: .heavy)) }
                        Text(item.label).font(.rascal(15, .heavy))
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(Capsule().fill(on ? Theme.sunshine : .white))
                    .foregroundStyle(Theme.ink)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.label)
                .accessibilityValue(on ? "selected" : "not selected")
                .accessibilityIdentifier("\(idPrefix).\(item.id)")
            }
        }
    }
}
