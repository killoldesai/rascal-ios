import SwiftUI

/// The soft paywall: price, trial length, the reminder and the cancel path, all in plain text.
struct PaywallView: View {
    @Environment(Entitlements.self) private var ent
    @Environment(\.dismiss) private var dismiss
    let reason: PaywallReason
    @State private var chosenAnnual = true
    @State private var showCancelHelp = false

    private var headline: String {
        switch reason {
        case .recipes: return "Want every recipe?"
        case .grocery: return "Ready to shop?"
        case .swaps: return "Swap as much as you like"
        }
    }

    private var annual: PremiumOffer? { ent.offers.first { $0.isAnnual } }
    private var monthly: PremiumOffer? { ent.offers.first { !$0.isAnnual } }
    private var chosen: PremiumOffer? { chosenAnnual ? (annual ?? monthly) : (monthly ?? annual) }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                HStack {
                    Spacer()
                    Button("Maybe later") { ent.paywall = nil; dismiss() }
                        .font(.rascal(16, .heavy))
                        .accessibilityIdentifier("paywall.later")
                }

                Image("RascalMaster")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 150)
                    .accessibilityHidden(true)

                Text("Rascal Premium")
                    .font(.rascal(30))
                    .accessibilityIdentifier("paywall.title")
                Text(headline)
                    .font(.rascal(18, .semibold))

                VStack(alignment: .leading, spacing: 10) {
                    benefit("Every recipe, not just one")
                    benefit("Swap any dinner, as often as you like")
                    benefit("The full grocery list, priced by pack")
                    benefit("Your week saved on this phone")
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if ent.offers.isEmpty {
                    unavailable
                } else {
                    if let a = annual { offerCard(a, selected: chosenAnnual) { chosenAnnual = true } }
                    if let m = monthly { offerCard(m, selected: !chosenAnnual) { chosenAnnual = false } }

                    Button {
                        if let chosen { Task { await ent.purchase(chosen) } }
                    } label: {
                        Text(ent.purchasing ? "One moment…" : buttonTitle)
                    }
                    .buttonStyle(ChunkyButtonStyle(fill: Theme.sunshine, shade: Theme.sunshineShade))
                    .disabled(ent.purchasing || chosen == nil)
                    .accessibilityIdentifier("paywall.start")
                }

                if let message = ent.message {
                    Text(message).font(.rascal(15, .semibold)).accessibilityIdentifier("paywall.message")
                }

                Text(fineprint)
                    .font(.rascal(13, .semibold))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.9))

                HStack(spacing: 22) {
                    Button("How to cancel") { showCancelHelp = true }
                        .accessibilityIdentifier("paywall.howtocancel")
                    Button("Restore purchases") { Task { await ent.restore() } }
                        .accessibilityIdentifier("paywall.restore")
                }
                .font(.rascal(15, .heavy))
                .padding(.bottom, 12)
            }
            .padding(.horizontal, 24)
            .padding(.top, 14)
        }
        .foregroundStyle(.white)
        .background(Theme.teal.ignoresSafeArea())
        .sheet(isPresented: $showCancelHelp) { CancelHelpView() }
        .task { if ent.offers.isEmpty { await ent.loadOffers() } }
    }

    private var buttonTitle: String {
        guard let c = chosen else { return "Continue" }
        if let days = c.trialDays { return "Start \(days)-day free trial" }
        return c.isAnnual ? "Subscribe for \(c.price)/year" : "Subscribe for \(c.price)/month"
    }

    private var fineprint: String {
        if let c = chosen, let days = c.trialDays {
            return "Free for \(days) days, then \(c.price)/year. We'll remind you the day before your trial ends. "
                + "Cancel anytime in Settings › Subscriptions."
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

    private func offerCard(_ o: PremiumOffer, selected: Bool, pick: @escaping () -> Void) -> some View {
        Button(action: pick) {
            VStack(alignment: .leading, spacing: 4) {
                if o.isAnnual {
                    if let days = o.trialDays {
                        Text("\(days) days free, then \(o.price)/year").font(.rascal(18))
                    } else {
                        Text("\(o.price)/year").font(.rascal(18))
                    }
                    if let w = o.perWeek { Text("about \(w) a week").font(.rascal(14, .semibold)) }
                } else {
                    Text("or \(o.price)/month, no trial").font(.rascal(18))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .foregroundStyle(Theme.ink)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.white))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(selected ? Theme.sunshine : .clear, lineWidth: 4))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(o.isAnnual ? "paywall.offer.annual" : "paywall.offer.monthly")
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
