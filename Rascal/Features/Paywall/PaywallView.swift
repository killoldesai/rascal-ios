import SwiftUI
import RascalPlanner

/// The soft paywall: price, trial length, what happens when, the reminder and the cancel path, all in plain text.
struct PaywallView: View {
    @Environment(Entitlements.self) private var ent
    @Environment(PlanStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let reason: PaywallReason
    @State private var chosenAnnual = true
    @State private var remindMe = true
    @State private var showCancelHelp = false

    private var headline: String {
        switch reason {
        case .nextWeek: return "Week 1 is done"
        case .recipes: return "Want every recipe?"
        case .grocery: return "Ready to shop?"
        case .swaps: return "Swap as much as you like"
        }
    }

    /// Only says something about the user's week when the numbers are real.
    private var subline: String? {
        guard reason == .nextWeek else { return nil }
        if let r = store.history.last {
            if r.stashed >= 1 { return "You stashed $\(Int(r.stashed.rounded())). Keep it going?" }
            if r.underBudget && r.budget != nil { return "You came in under budget. Keep it going?" }
        }
        return "Keep the weeks coming?"
    }

    private var benefits: [String] {
        if reason == .nextWeek {
            return ["A fresh week of dinners, every week",
                    "Every recipe and swap, no limits",
                    "The full grocery list, priced by pack",
                    "Your savings history on this phone"]
        }
        return ["Every recipe, not just one",
                "Swap any dinner, as often as you like",
                "The full grocery list, priced by pack",
                "Your week saved on this phone"]
    }

    private var annual: PremiumOffer? { ent.offers.first { $0.isAnnual } }
    private var monthly: PremiumOffer? { ent.offers.first { !$0.isAnnual } }
    private var chosen: PremiumOffer? { chosenAnnual ? (annual ?? monthly) : (monthly ?? annual) }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                HStack {
                    Spacer()
                    Button("Maybe later") { ent.paywall = nil; dismiss() }
                        .font(.rascal(16, .heavy))
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("paywall.later")
                }

                RascalAnimation(loop: "holding-sign", height: 120)

                VStack(spacing: 4) {
                    Text("Rascal Premium")
                        .font(.rascal(30))
                        .accessibilityIdentifier("paywall.title")
                    Text(headline)
                        .font(.rascal(18, .semibold))
                    if let subline {
                        Text(subline)
                            .font(.rascal(16, .heavy))
                            .multilineTextAlignment(.center)
                            .accessibilityIdentifier("paywall.subline")
                    }
                }

                if reason == .grocery, let plan = store.plan, !plan.lines.isEmpty { listTeaser(plan) }

                VStack(alignment: .leading, spacing: 10) {
                    ForEach(benefits, id: \.self) { benefit($0) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if ent.offers.isEmpty {
                    unavailable
                } else {
                    HStack(alignment: .top, spacing: 12) {
                        if let a = annual { planCard(a, selected: chosenAnnual || monthly == nil) { chosenAnnual = true } }
                        if let m = monthly { planCard(m, selected: !chosenAnnual || annual == nil) { chosenAnnual = false } }
                    }

                    if let c = chosen, let days = c.trialDays {
                        trialBlock(days: days, price: c.price)
                    }

                }

                if let message = ent.message {
                    Text(message).font(.rascal(15, .semibold)).accessibilityIdentifier("paywall.message")
                }

                Text(fineprint)
                    .font(.rascal(13, .semibold))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.9))

                VStack(spacing: 6) {
                    HStack(spacing: 22) {
                        Button("How to cancel") { showCancelHelp = true }
                            .accessibilityIdentifier("paywall.howtocancel")
                        Button("Restore purchases") { Task { await ent.restore() } }
                            .accessibilityIdentifier("paywall.restore")
                    }
                    HStack(spacing: 22) {
                        Link("Terms of Use", destination: Links.terms)
                            .accessibilityIdentifier("paywall.terms")
                        Link("Privacy Policy", destination: Links.privacy)
                            .accessibilityIdentifier("paywall.privacy")
                    }
                }
                .font(.rascal(15, .heavy))
                .padding(.bottom, 12)
            }
            .padding(.horizontal, 24)
            .padding(.top, 10)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !ent.offers.isEmpty { ctaBar }
        }
        .foregroundStyle(.white)
        .background(Theme.teal.ignoresSafeArea())
        .sheet(isPresented: $showCancelHelp) { CancelHelpView() }
        .task { if ent.offers.isEmpty { await ent.loadOffers() } }
    }

    /// The main button stays on screen while the rest scrolls.
    private var ctaBar: some View {
        VStack(spacing: 8) {
            Button {
                if let chosen { Task { await ent.purchase(chosen, remind: remindMe) } }
            } label: {
                Text(ent.purchasing ? "One moment…" : buttonTitle)
            }
            .buttonStyle(ChunkyButtonStyle(fill: Theme.sunshine, shade: Theme.sunshineShade))
            .disabled(ent.purchasing || chosen == nil)
            .accessibilityIdentifier("paywall.start")

            Text(chosen?.trialDays != nil ? "Nothing is charged today. Cancel anytime." : "Cancel anytime.")
                .font(.rascal(14, .heavy))
                .accessibilityIdentifier("paywall.reassure")
        }
        .padding(.horizontal, 24)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(Theme.teal.shadow(.drop(color: .black.opacity(0.12), radius: 6, y: -2)))
    }

    private var buttonTitle: String {
        guard let c = chosen else { return "Continue" }
        if let days = c.trialDays { return "Start \(days)-day free trial" }
        return c.isAnnual ? "Subscribe for \(c.price)/year" : "Subscribe for \(c.price)/month"
    }

    private var fineprint: String {
        if let c = chosen, let days = c.trialDays {
            let reminder = remindMe ? " We'll remind you the day before your trial ends." : ""
            return "Free for \(days) days, then \(c.price)/year.\(reminder) Cancel anytime in Settings › Subscriptions."
        }
        return "Renews automatically until you cancel. Cancel anytime in Settings › Subscriptions."
    }

    private var unavailable: some View {
        VStack(spacing: 10) {
            Text("Prices aren't available right now.")
                .font(.rascal(17, .heavy))
            Text("Check your connection and try again.")
                .font(.rascal(15, .semibold))
            Button("Try again") { Task { await ent.loadOffers() } }
                .buttonStyle(ChunkyButtonStyle(shade: Theme.tealShade))
        }
        .padding(.vertical, 8)
    }

    private func benefit(_ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 20))
            Text(text).font(.rascal(16, .heavy))
        }
    }

    /// Their own grocery list, so the ask is about something real. Only the count and the total, no items.
    private func listTeaser(_ plan: Plan) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "lock.fill").font(.system(size: 18, weight: .bold))
            Text("Your list is ready: \(plan.lines.count) items, $\(Int(plan.registerTotal.rounded())) at the register")
                .font(.rascal(15, .heavy))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .foregroundStyle(Theme.ink)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.white))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("paywall.teaser")
    }

    private func planCard(_ o: PremiumOffer, selected: Bool, pick: @escaping () -> Void) -> some View {
        let save = o.isAnnual ? ent.savePercent : nil
        let name = o.isAnnual ? "Annual" : "Monthly"
        let unit = o.isAnnual ? "per year" : "per month"
        return Button(action: pick) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 18, weight: .bold))
                    Text(name).font(.rascal(15, .heavy))
                    Spacer(minLength: 0)
                }
                if let save {
                    Text("Save \(save)%")
                        .font(.rascal(12, .heavy))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Theme.mint))
                }
                Text(o.price).font(.rascal(30)).minimumScaleFactor(0.7).lineLimit(1)
                Text(unit).font(.rascal(14, .heavy))
                if let w = o.perWeek {
                    Text("about \(w) a week").font(.rascal(13, .semibold)).foregroundStyle(Theme.inkSoft)
                }
                if o.isAnnual, let days = o.trialDays {
                    Text("\(days) days free first").font(.rascal(13, .semibold)).foregroundStyle(Theme.inkSoft)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .foregroundStyle(Theme.ink)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.white))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(selected ? Theme.sunshine : .clear, lineWidth: 4))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenLabel(name: name, unit: unit, offer: o, save: save))
        .accessibilityAddTraits(.isButton)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(o.isAnnual ? "paywall.offer.annual" : "paywall.offer.monthly")
    }

    private func spokenLabel(name: String, unit: String, offer o: PremiumOffer, save: Int?) -> String {
        var parts = ["\(name), \(o.price) \(unit)"]
        if let w = o.perWeek { parts.append("about \(w) a week") }
        if let save { parts.append("save \(save) percent") }
        if o.isAnnual, let days = o.trialDays { parts.append("\(days) days free first") }
        return parts.joined(separator: ", ")
    }

    /// What happens when, with real dates, plus the reminder choice.
    private func trialBlock(days: Int, price: String) -> some View {
        func day(_ n: Int) -> String {
            Date().addingTimeInterval(Double(n) * 86_400).formatted(.dateTime.month(.abbreviated).day())
        }
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                timelineRow("Today", "Your \(days)-day free trial starts")
                if remindMe && days > 1 { timelineRow(day(days - 1), "We remind you the day before") }
                timelineRow(day(days), "\(price) is charged unless you cancel")
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("paywall.timeline")
            Toggle(isOn: $remindMe) {
                Text("Remind me the day before my trial ends").font(.rascal(15, .heavy))
            }
            .tint(Theme.sunshine)
            .accessibilityIdentifier("paywall.remind")
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.white.opacity(0.16)))
    }

    private func timelineRow(_ when: String, _ what: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Circle().fill(.white).frame(width: 10, height: 10)
            Text(when).font(.rascal(14, .heavy)).frame(width: 56, alignment: .leading)
            Text(what).font(.rascal(14, .semibold)).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Plain-language cancel help, one tap from the paywall.
struct CancelHelpView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("How to cancel")
                    .font(.rascal(28))
                    .accessibilityIdentifier("cancel.title")
                Spacer()
                Button("Close") { dismiss() }
                    .font(.rascal(17, .heavy))
                    .accessibilityIdentifier("cancel.close")
            }
            Text("You can cancel any time. Cancel at least a day before your trial ends and you won't be charged.")
                .font(.rascal(16, .semibold))
            VStack(alignment: .leading, spacing: 10) {
                step(1, "Open the Settings app on your iPhone.")
                step(2, "Tap your name at the top, then Subscriptions.")
                step(3, "Choose Rascal Premium, then Cancel Subscription.")
            }
            Button("Open my subscriptions") {
                if let url = URL(string: "https://apps.apple.com/account/subscriptions") { openURL(url) }
            }
            .buttonStyle(ChunkyButtonStyle(shade: Theme.tealShade))
            Text("Apple handles all billing, so cancelling happens in Settings, not inside Rascal.")
                .font(.rascal(13, .semibold))
                .foregroundStyle(Theme.inkSoft)
            Spacer()
        }
        .padding(24)
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.sunshine.ignoresSafeArea())
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(n)")
                .font(.rascal(16, .heavy))
                .frame(width: 30, height: 30)
                .background(Circle().fill(.white))
            Text(text).font(.rascal(16, .semibold))
        }
    }
}
