import SwiftUI
import RascalPlanner

/// Me and settings: the answers behind the plan, the subscription, and a few switches.
struct MeView: View {
    @Environment(PlanStore.self) private var store
    @Environment(Entitlements.self) private var ent
    @Environment(AppSettings.self) private var settings
    @Environment(\.openURL) private var openURL

    var onBack: () -> Void
    var onHousehold: () -> Void
    var onRules: () -> Void
    var onStartOver: () -> Void

    @State private var showCancelHelp = false
    @State private var confirmReset = false

    private let allergyNames = ["peanut": "Peanuts", "tree_nut": "Tree nuts", "milk": "Milk", "egg": "Eggs",
                                "wheat": "Wheat", "soy": "Soy", "fish": "Fish", "shellfish": "Shellfish",
                                "sesame": "Sesame"]
    private let equipmentNames = ["stovetop": "Stove", "oven": "Oven", "microwave": "Microwave",
                                  "air_fryer": "Air fryer", "slow_cooker": "Slow cooker", "rice_cooker": "Rice cooker"]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Back", action: onBack).font(.rascal(17, .heavy))
                    .accessibilityIdentifier("me.back")
                Spacer()
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Me")
                        .font(.rascal(32))
                        .accessibilityIdentifier("me.title")
                    answersCard
                    subscriptionCard
                    switchesCard
                    footer
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 28)
            }
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.lilac.ignoresSafeArea())
        .sheet(isPresented: $showCancelHelp) { CancelHelpView() }
        .alert("Start over?", isPresented: $confirmReset) {
            Button("Start over", role: .destructive) { onStartOver() }
            Button("Keep my week", role: .cancel) {}
        } message: {
            Text("This clears your answers, this week's plan, your pantry, your history and the prices learned from receipts from this phone.")
        }
    }

    // MARK: Answers

    private var household: Household { store.household }

    private var householdText: String {
        let a = household.adults, k = household.kids
        return "\(a) adult\(a == 1 ? "" : "s")" + (k > 0 ? ", \(k) kid\(k == 1 ? "" : "s")" : "")
    }

    private var budgetText: String {
        guard let b = household.budget else { return "None" }
        return "$\(Int(b)) · \(household.budgetScope == "total" ? "all food" : "dinners")"
    }

    private var noGoText: String {
        let allergies = household.allergies.sorted().compactMap { allergyNames[$0] }
        let names = Dictionary(uniqueKeysWithValues: store.catalogItems.map { ($0.id, $0.name) })
        let skips = household.dislikes.sorted().compactMap { names[$0] }
        let all = allergies + skips
        return all.isEmpty ? "None" : all.joined(separator: ", ")
    }

    private var kitchenText: String {
        let order = ["stovetop", "oven", "microwave", "air_fryer", "slow_cooker", "rice_cooker"]
        let have = order.filter { household.equipment.contains($0) }.compactMap { equipmentNames[$0] }
        return have.isEmpty ? "None" : have.joined(separator: ", ")
    }

    private var answersCard: some View {
        VStack(spacing: 0) {
            row("Household", householdText, id: "household", action: onHousehold)
            Divider()
            row("Weekly budget", budgetText, id: "budget", action: onHousehold)
            Divider()
            row("No-go foods", noGoText, id: "nogo", action: onRules)
            Divider()
            row("Kitchen", kitchenText, id: "kitchen", action: onRules)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(.white))
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Theme.lilacShade).offset(y: 5))
    }

    private func row(_ title: String, _ value: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title).font(.rascal(16, .heavy))
                Spacer(minLength: 12)
                Text(value)
                    .font(.rascal(15, .heavy))
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(2)
                    .multilineTextAlignment(.trailing)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .heavy))
            }
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("me.row.\(id)")
    }

    // MARK: Subscription

    private var subscriptionCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            if ent.isPremium {
                let annual = ent.renewal?.isAnnual ?? true
                Text("RASCAL PREMIUM · \(annual ? "YEARLY" : "MONTHLY")")
                    .font(.rascal(13, .heavy)).foregroundStyle(Color(hex: 0xFFE28A))
                if let r = ent.renewal {
                    Text(r.isTrial ? "Free trial ends \(dateText(r.date))" : "Renews \(dateText(r.date))")
                        .font(.rascal(17, .heavy))
                    if r.isTrial, let price = ent.offers.first(where: { $0.isAnnual })?.price {
                        Text("Then \(price)/year. We'll remind you the day before.")
                            .font(.rascal(14, .semibold)).foregroundStyle(Color(hex: 0xD6DBE6))
                    }
                } else {
                    Text("Premium is on").font(.rascal(17, .heavy))
                }
                HStack(spacing: 10) {
                    Button("How to cancel") { showCancelHelp = true }
                        .accessibilityIdentifier("me.cancelhelp")
                        .subscriptionButton(filled: true)
                    Button("Manage plan") {
                        if let url = URL(string: "https://apps.apple.com/account/subscriptions") { openURL(url) }
                    }
                    .accessibilityIdentifier("me.manage")
                    .subscriptionButton(filled: false)
                }
                .padding(.top, 8)
            } else {
                Text("RASCAL FREE").font(.rascal(13, .heavy)).foregroundStyle(Color(hex: 0xFFE28A))
                Text(ent.freeWeekDone ? "Your free week is done" : "Your first week is free")
                    .font(.rascal(17, .heavy))
                Text(ent.freeWeekDone
                     ? "Premium plans every new week and unlocks every recipe, swap and the grocery list."
                     : "Premium keeps the weeks coming: a fresh plan every week, with every recipe, swap and the grocery list.")
                    .font(.rascal(14, .semibold)).foregroundStyle(Color(hex: 0xD6DBE6))
                Button("See Premium") { ent.paywall = .nextWeek }
                    .accessibilityIdentifier("me.premium")
                    .subscriptionButton(filled: true)
                    .padding(.top, 8)
            }
        }
        .foregroundStyle(.white)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Theme.ink))
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Color(hex: 0x0B0F1A)).offset(y: 5))
    }

    private func dateText(_ d: Date) -> String {
        d.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    // MARK: Switches

    private var switchesCard: some View {
        VStack(spacing: 0) {
            Toggle(isOn: Binding(get: { settings.remindersOn }, set: { on in Task { await settings.setReminders(on) } })) {
                switchLabel("Dinner reminders", "Sunday plan nudge and a 4pm \"what's for dinner\"")
            }
            .tint(Theme.mintShade)
            .accessibilityIdentifier("me.reminders")
            if let msg = settings.reminderMessage {
                Text(msg).font(.rascal(13, .semibold)).foregroundStyle(Theme.coralShade)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 8)
            }
            Divider()
            Toggle(isOn: Binding(get: { settings.calmMode }, set: { settings.setCalm($0) })) {
                switchLabel("Calm mode", "Rascal holds still")
            }
            .tint(Theme.mintShade)
            .accessibilityIdentifier("me.calm")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(.white))
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Theme.lilacShade).offset(y: 5))
    }

    private func switchLabel(_ title: String, _ sub: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.rascal(16, .heavy))
            Text(sub).font(.rascal(13, .semibold)).foregroundStyle(Theme.inkSoft)
        }
        .padding(.vertical, 6)
    }

    // MARK: Footer

    private var footer: some View {
        VStack(spacing: 12) {
            Button("Start over") { confirmReset = true }
                .font(.rascal(15, .heavy))
                .foregroundStyle(Theme.ink)
                .accessibilityIdentifier("me.startover")
            HStack(spacing: 22) {
                Link("Terms of Use", destination: Links.terms)
                    .accessibilityIdentifier("me.terms")
                Link("Privacy Policy", destination: Links.privacy)
                    .accessibilityIdentifier("me.privacy")
            }
            .font(.rascal(14, .heavy))
            .foregroundStyle(Theme.ink)
            Text(versionText)
                .font(.rascal(12, .semibold))
                .foregroundStyle(Theme.ink.opacity(0.7))
                .accessibilityIdentifier("me.version")
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }

    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let v = info?["CFBundleShortVersionString"] as? String ?? "?"
        let b = info?["CFBundleVersion"] as? String ?? "?"
        return "Rascal \(v) (\(b))"
    }
}

private extension View {
    /// The two small buttons on the subscription card.
    func subscriptionButton(filled: Bool) -> some View {
        self.font(.rascal(15, .heavy))
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(filled ? Color.white : Color.white.opacity(0.16)))
            .foregroundStyle(filled ? Theme.ink : Color.white)
    }
}
