import SwiftUI
import RascalPlanner

/// Who's eating and what the week may cost. Feeds the planner directly.
struct HouseholdView: View {
    @Environment(PlanStore.self) private var store
    var onNext: () -> Void
    var onBack: (() -> Void)? = nil

    private let diets = HouseholdOptions.diets

    var body: some View {
        @Bindable var store = store
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if let onBack {
                    Button("Back", action: onBack)
                        .font(.rascal(17, .heavy))
                        .accessibilityIdentifier("household.back")
                }
                Text("Who's at the table?")
                    .font(.rascal(32))
                    .accessibilityIdentifier("household.title")

                card {
                    stepperRow("Adults", value: $store.household.adults, range: 1...6, id: "adults")
                    Divider()
                    stepperRow("Kids", value: $store.household.kids, range: 0...6, id: "kids")
                }

                Text("How do you eat?").font(.rascal(22))
                FlowChips(items: diets.map { $0.label }, selected: diets.first { $0.id == store.household.diet }?.label ?? "") { label in
                    if let d = diets.first(where: { $0.label == label }) { store.household.diet = d.id }
                }

                Text("Weekly budget").font(.rascal(22))
                card {
                    HStack {
                        Text("$\(Int(store.household.budget ?? 70))")
                            .font(.rascal(34))
                            .accessibilityIdentifier("household.budget")
                        Spacer()
                        Stepper("", value: budgetBinding, in: 20...300, step: 5)
                            .labelsHidden()
                    }
                    Picker("Covers", selection: $store.household.budgetScope) {
                        Text("Dinners only").tag("dinners")
                        Text("All my food").tag("total")
                    }
                    .pickerStyle(.segmented)
                }

                Button("Next", action: onNext)
                    .buttonStyle(ChunkyButtonStyle(shade: Theme.tealShade))
                    .accessibilityIdentifier("household.next")
                .padding(.top, 4)
            }
            .padding(24)
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.sunshine.ignoresSafeArea())
    }

    private var budgetBinding: Binding<Double> {
        Binding(get: { store.household.budget ?? 70 }, set: { store.household.budget = $0 })
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14, content: content)
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.white))
    }

    private func stepperRow(_ title: String, value: Binding<Int>, range: ClosedRange<Int>, id: String) -> some View {
        HStack {
            Text(title).font(.rascal(20))
            Spacer()
            Text("\(value.wrappedValue)")
                .font(.rascal(22))
                .frame(minWidth: 28)
                .accessibilityIdentifier("household.\(id)")
            Stepper("", value: value, in: range).labelsHidden()
        }
    }
}

/// Wrapping row of single-choice chips.
struct FlowChips: View {
    let items: [String]
    let selected: String
    var idPrefix: String? = nil
    let onPick: (String) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 10)], alignment: .leading, spacing: 10) {
            ForEach(items, id: \.self) { item in
                Button { onPick(item) } label: {
                    Text(item)
                        .font(.rascal(16, .heavy))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Capsule().fill(item == selected ? Theme.ink : .white))
                        .foregroundStyle(item == selected ? .white : Theme.ink)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(idPrefix.map { "\($0).\(item.lowercased().replacingOccurrences(of: " ", with: "-"))" } ?? "")
                .accessibilityAddTraits(item == selected ? .isSelected : [])
            }
        }
    }
}
