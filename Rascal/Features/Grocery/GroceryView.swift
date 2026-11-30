import SwiftUI
import RascalPlanner

/// The shopping list for the week: grouped by aisle, priced by the pack you actually buy.
struct GroceryView: View {
    @Environment(PlanStore.self) private var store
    var onBack: () -> Void

    /// Aisle order and display names.
    private static let aisles: [(id: String, name: String)] = [
        ("produce", "Produce"), ("meat", "Meat"), ("seafood", "Fish & seafood"), ("protein", "Protein"),
        ("eggs", "Eggs"), ("dairy", "Dairy"), ("bakery", "Bakery"), ("frozen", "Frozen"),
        ("canned", "Cans & jars"), ("grains", "Rice, pasta & grains"), ("sauces", "Sauces"),
        ("spices", "Spices"), ("baking", "Baking"), ("oils", "Oils"), ("pantry", "Pantry"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            header
            if let plan = store.plan {
                let toBuy = plan.lines.filter { !$0.owned }
                let have = plan.lines.filter { $0.owned }
                ScrollView {
                    VStack(spacing: 14) {
                        summary(plan, toBuy)
                        ForEach(sections(toBuy), id: \.name) { section in
                            sectionCard(section.name, section.lines)
                        }
                        if !have.isEmpty { haveCard(have) }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                }
            }
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.mint.ignoresSafeArea())
    }

    private var header: some View {
        HStack {
            Button("Back", action: onBack).font(.rascal(17, .heavy))
            Spacer()
            Text("Grocery list")
                .font(.rascal(26))
                .accessibilityIdentifier("grocery.title")
            Spacer()
            Text("Back").font(.rascal(17, .heavy)).hidden()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private func summary(_ plan: Plan, _ toBuy: [GroceryLine]) -> some View {
        let done = toBuy.filter { store.bought.contains($0.ingredientId) }.count
        return VStack(spacing: 4) {
            Text("$\(Int(plan.registerTotal.rounded())) at the register")
                .font(.rascal(30))
                .accessibilityIdentifier("grocery.total")
            Text("$\(Int(plan.weekMid.rounded())) of it is this week's dinners; the rest is stock you'll use again")
                .font(.rascal(14, .semibold))
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.inkSoft)
            Text("\(done) of \(toBuy.count) in the cart")
                .font(.rascal(15, .heavy))
                .padding(.top, 4)
                .accessibilityIdentifier("grocery.progress")
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.white))
    }

    private struct Aisle { let name: String; let lines: [GroceryLine] }

    private func sections(_ lines: [GroceryLine]) -> [Aisle] {
        var out: [Aisle] = []
        var used = Set<String>()
        for aisle in Self.aisles {
            let group = lines.filter { $0.category == aisle.id }
            if !group.isEmpty { out.append(Aisle(name: aisle.name, lines: group)); used.insert(aisle.id) }
        }
        let rest = lines.filter { !used.contains($0.category) }
        if !rest.isEmpty { out.append(Aisle(name: "Other", lines: rest)) }
        return out
    }

    private func sectionCard(_ name: String, _ lines: [GroceryLine]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name).font(.rascal(18)).padding(.bottom, 8)
            ForEach(Array(lines.enumerated()), id: \.element.ingredientId) { i, line in
                if i > 0 { Divider() }
                row(line)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.white))
    }

    private func packText(_ line: GroceryLine) -> String {
        line.packs.map { $0.count == 1 ? $0.label : "\($0.count) × \($0.label)" }.joined(separator: " + ")
    }

    private func row(_ line: GroceryLine) -> some View {
        let got = store.bought.contains(line.ingredientId)
        return HStack(spacing: 12) {
            Button { store.toggleBought(line.ingredientId) } label: {
                Image(systemName: got ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(got ? Theme.mintShade : Theme.inkSoft)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(got ? "Unmark \(line.name)" : "Mark \(line.name) as bought")
            .accessibilityIdentifier("grocery.check.\(line.ingredientId)")

            VStack(alignment: .leading, spacing: 2) {
                Text(line.name)
                    .font(.rascal(17))
                    .strikethrough(got)
                Text(packText(line))
                    .font(.rascal(13, .semibold))
                    .foregroundStyle(Theme.inkSoft)
            }
            .opacity(got ? 0.5 : 1)

            Spacer()
            Text("$\(String(format: "%.2f", line.registerMid))")
                .font(.rascal(16, .heavy))
                .opacity(got ? 0.5 : 1)
        }
        .padding(.vertical, 4)
        .contextMenu {
            Button("I already have this") { store.haveAtHome(line.ingredientId) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("grocery.row.\(line.ingredientId)")
    }

    private func haveCard(_ lines: [GroceryLine]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Already in your kitchen").font(.rascal(18))
            Text(lines.map { $0.name }.joined(separator: ", "))
                .font(.rascal(14, .semibold))
                .foregroundStyle(Theme.inkSoft)
            Text("Touch and hold any item above if you already have it.")
                .font(.rascal(13, .semibold))
                .foregroundStyle(Theme.inkSoft)
                .padding(.top, 2)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.white.opacity(0.85)))
    }
}
