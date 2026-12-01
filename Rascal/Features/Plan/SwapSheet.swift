import SwiftUI
import RascalPlanner

struct SwapTarget: Identifiable {
    let id: Int          // the meal's position in the week
}

/// Better-fitting replacements for one dinner, with what each does to the week's cost.
struct SwapSheet: View {
    @Environment(PlanStore.self) private var store
    @Environment(Entitlements.self) private var ent
    @Environment(\.dismiss) private var dismiss
    let index: Int
    @State private var options: [SwapOption] = []
    @State private var loaded = false

    private var current: PlanMeal? {
        guard let plan = store.plan, plan.meals.indices.contains(index) else { return nil }
        return plan.meals[index]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Swap this dinner")
                    .font(.rascal(26))
                    .accessibilityIdentifier("swap.title")
                Spacer()
                Button("Close") { dismiss() }
                    .font(.rascal(17, .heavy))
                    .accessibilityIdentifier("swap.close")
            }
            if let current {
                Text("Instead of \(current.title)")
                    .font(.rascal(15, .semibold))
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(2)
            }
            ScrollView {
                VStack(spacing: 12) {
                    if loaded && options.isEmpty {
                        Text("Nothing else fits your rules right now.")
                            .font(.rascal(16, .semibold))
                            .padding(.top, 20)
                    }
                    ForEach(Array(options.enumerated()), id: \.offset) { i, option in
                        optionCard(i, option)
                    }
                }
            }
        }
        .padding(22)
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.sunshine.ignoresSafeArea())
        .onAppear {
            guard !loaded else { return }
            options = store.swapOptions(index)
            loaded = true
        }
    }

    private func changeText(_ change: Double) -> String {
        if abs(change) < 0.005 { return "Same cost" }
        return (change < 0 ? "Saves $" : "Adds $") + String(format: "%.2f", abs(change))
    }

    private func optionCard(_ i: Int, _ o: SwapOption) -> some View {
        Button {
            store.applySwap(index, o)
            ent.recordSwap()
            dismiss()
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top) {
                    Text(o.title)
                        .font(.rascal(18))
                        .multilineTextAlignment(.leading)
                        .lineLimit(3)
                    Spacer(minLength: 8)
                    Text(changeText(o.costChange))
                        .font(.rascal(14, .heavy))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(o.costChange <= 0 ? Theme.mint : Theme.coral))
                }
                Text("\(o.cuisine) · \(o.minutes) min · week $\(String(format: "%.2f", o.newWeekCost))")
                    .font(.rascal(13, .semibold))
                    .foregroundStyle(Theme.inkSoft)
                if !o.sharesWith.isEmpty {
                    Text("Shares groceries with \(o.sharesWith.count) other \(o.sharesWith.count == 1 ? "dinner" : "dinners")")
                        .font(.rascal(13, .semibold))
                        .foregroundStyle(Theme.inkSoft)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.white))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("swap.option.\(i)")
    }
}
