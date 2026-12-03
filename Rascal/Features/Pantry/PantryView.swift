import SwiftUI
import RascalPlanner

/// "Rascal's stash shelf": tick what you already own and it comes off the bill.
struct PantryView: View {
    @Environment(PlanStore.self) private var store
    var onBack: () -> Void

    @State private var search = ""
    @FocusState private var searchFocused: Bool

    /// Shelf sections, in order; each lists the catalog categories it gathers.
    private let sections: [(title: String, categories: Set<String>)] = [
        ("Oils, sauces & spices", ["oils", "sauces", "spices", "baking", "pantry"]),
        ("Rice, pasta & grains", ["grains"]),
        ("Cans & jars", ["canned"]),
        ("Fridge", ["dairy", "eggs"]),
        ("Produce", ["produce"]),
        ("Meat & fish", ["meat", "seafood", "protein"]),
        ("Freezer", ["frozen"]),
        ("Bakery", ["bakery"]),
    ]

    var body: some View {
        @Bindable var store = store
        VStack(spacing: 0) {
            HStack {
                Button("Back", action: onBack).font(.rascal(17, .heavy))
                    .accessibilityIdentifier("pantry.back")
                Spacer()
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    summaryCard
                    basicsCard
                    searchField
                    ForEach(visibleSections, id: \.title) { section in
                        shelf(section.title, section.items)
                    }
                    if visibleSections.isEmpty {
                        Text("Nothing on the shelf matches “\(search)”.")
                            .font(.rascal(16, .semibold))
                            .padding(.top, 8)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 28)
            }
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.teal.ignoresSafeArea())
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Rascal's stash shelf")
                .font(.rascal(30))
                .accessibilityIdentifier("pantry.title")
            Text("Tick what you already have. It comes off the bill.")
                .font(.rascal(16, .semibold))
        }
    }

    private var summaryCard: some View {
        let owned = store.household.pantry.count
        let off = store.pantrySavings
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("$\(String(format: "%.2f", off)) off")
                    .font(.rascal(26))
                    .accessibilityIdentifier("pantry.saved")
                Text("\(owned) item\(owned == 1 ? "" : "s") you already own")
                    .font(.rascal(14, .semibold))
                    .foregroundStyle(Theme.inkSoft)
                    .accessibilityIdentifier("pantry.count")
            }
            Spacer()
            RascalAnimation(loop: "idle", height: 76)
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(hex: 0xDDF5EC)))
    }

    private var basicsCard: some View {
        @Bindable var store = store
        return Toggle(isOn: Binding(get: { store.household.assumeBasics }, set: { store.setAssumeBasics($0) })) {
            VStack(alignment: .leading, spacing: 2) {
                Text("I have the basics").font(.rascal(17, .heavy))
                Text("Salt, pepper, oil, sugar and flour. Switch off to price them in.")
                    .font(.rascal(13, .semibold))
                    .foregroundStyle(Theme.inkSoft)
            }
        }
        .tint(Theme.mintShade)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(.white))
        .accessibilityIdentifier("pantry.basics")
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
            TextField("Search the shelf", text: $search)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($searchFocused)
                .submitLabel(.done)
                .onSubmit { searchFocused = false }
                .accessibilityIdentifier("pantry.search")
        }
        .font(.rascal(16, .semibold))
        .padding(.horizontal, 14)
        .frame(height: 48)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.white))
    }

    private struct Shelf { let title: String; let items: [Ingredient] }

    private var visibleSections: [Shelf] {
        let items = store.catalogItems.filter {
            search.isEmpty || $0.name.localizedCaseInsensitiveContains(search)
        }
        var used = Set<String>()
        var out: [Shelf] = []
        for section in sections {
            let group = items.filter { section.categories.contains($0.category) }
            group.forEach { used.insert($0.id) }
            if !group.isEmpty { out.append(Shelf(title: section.title, items: group)) }
        }
        let rest = items.filter { !used.contains($0.id) }
        if !rest.isEmpty { out.append(Shelf(title: "Other", items: rest)) }
        return out
    }

    private func shelf(_ title: String, _ items: [Ingredient]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased())
                .font(.rascal(13, .heavy))
                .foregroundStyle(.white.opacity(0.9))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 8)], alignment: .leading, spacing: 8) {
                ForEach(items, id: \.id) { item in chip(item) }
            }
        }
    }

    private func chip(_ item: Ingredient) -> some View {
        let basic = Tuning.basicIds.contains(item.id)
        let on = store.household.pantry.contains(item.id) || (basic && store.household.assumeBasics)
        let price = item.packs.first(where: { $0.isDefault })?.seedPrice ?? item.packs.first?.seedPrice ?? 0
        return Button {
            if !(basic && store.household.assumeBasics) { store.togglePantry(item.id) }
        } label: {
            HStack(spacing: 8) {
                if on { Image(systemName: "checkmark").font(.system(size: 13, weight: .heavy)) }
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.name)
                        .font(.rascal(15, .heavy))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text("$\(String(format: "%.2f", price))")
                        .font(.rascal(12, .heavy))
                        .strikethrough(on)
                        .foregroundStyle(on ? Color(hex: 0xA8B1C2) : Theme.inkSoft)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(on ? Theme.ink : .white))
            .foregroundStyle(on ? .white : Theme.ink)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.name)
        .accessibilityValue(on ? "owned" : "not owned")
        .accessibilityIdentifier("pantry.item.\(item.id)")
    }
}

/// The basics the planner assumes you own (mirrors the planner's list).
enum Tuning {
    static let basicIds: Set<String> = ["salt", "black_pepper", "garlic_powder", "vegetable_oil", "olive_oil", "sugar", "flour"]
}
