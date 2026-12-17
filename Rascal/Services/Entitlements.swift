import Foundation
import Observation
import StoreKit
import UserNotifications

/// Why the paywall is showing (it never appears before the first plan exists).
enum PaywallReason: String, Identifiable {
    case recipes, grocery, swaps
    var id: String { rawValue }
}

/// One way to subscribe, with the exact text the paywall must show.
struct PremiumOffer: Identifiable {
    let id: String
    let isAnnual: Bool
    let price: String          // "$34.99", straight from the App Store
    let perWeek: String?       // "$0.67" for the annual plan
    let trialDays: Int?        // 7, only if this Apple ID is eligible for the free trial
    fileprivate let product: Product?
}

/// Premium status and the soft paywall rules.
/// Free: onboarding, a planned week with its price, one full recipe, one swap.
/// Premium: every recipe, unlimited swaps, the grocery list.
@MainActor
@Observable
final class Entitlements {
    static let annualID = "rascal.premium.annual"
    static let monthlyID = "rascal.premium.monthly"

    var isPremium = false
    var offers: [PremiumOffer] = []
    var loadFailed = false
    var purchasing = false
    var message: String?
    var paywall: PaywallReason?

    /// When the current subscription renews or its free trial ends (nil if unknown).
    struct Renewal { let date: Date; let isTrial: Bool; let isAnnual: Bool }
    var renewal: Renewal?

    private(set) var freeRecipeId: String?
    private(set) var swapsUsed = 0

    /// UI tests: `-stub-store` fakes the App Store (purchase succeeds), `-stub-premium` starts premium.
    private let stub: Bool
    private var updatesTask: Task<Void, Never>?
    private let defaults = UserDefaults.standard

    init() {
        let args = ProcessInfo.processInfo.arguments
        stub = args.contains("-stub-store") || args.contains("-stub-premium")
        if args.contains("-reset-state") {
            defaults.removeObject(forKey: "free.recipe")
            defaults.removeObject(forKey: "free.swaps")
        }
        freeRecipeId = defaults.string(forKey: "free.recipe")
        swapsUsed = defaults.integer(forKey: "free.swaps")
        if args.contains("-stub-premium") { isPremium = true }
    }

    /// Call once at launch.
    func start() async {
        if stub {
            offers = [
                PremiumOffer(id: Self.annualID, isAnnual: true, price: "$34.99", perWeek: "$0.67", trialDays: 7, product: nil),
                PremiumOffer(id: Self.monthlyID, isAnnual: false, price: "$7.99", perWeek: nil, trialDays: nil, product: nil),
            ]
            return
        }
        updatesTask = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let transaction) = update { await transaction.finish() }
                await self?.refresh()
            }
        }
        await refresh()
        await loadOffers()
    }

    func refresh() async {
        guard !stub else { return }
        var active = false
        var found: Renewal?
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result, t.revocationDate == nil,
               t.productID == Self.annualID || t.productID == Self.monthlyID {
                active = true
                if let date = t.expirationDate {
                    var trial = false
                    if #available(iOS 17.2, *) { trial = t.offerType == .introductory }
                    found = Renewal(date: date, isTrial: trial, isAnnual: t.productID == Self.annualID)
                }
            }
        }
        isPremium = active
        renewal = active ? found : nil
    }

    func loadOffers() async {
        guard !stub else { return }
        do {
            let products = try await Product.products(for: [Self.annualID, Self.monthlyID])
            var out: [PremiumOffer] = []
            for p in products.sorted(by: { $0.id == Self.annualID && $1.id != Self.annualID }) {
                let isAnnual = p.id == Self.annualID
                var trial: Int? = nil
                if let intro = p.subscription?.introductoryOffer, intro.paymentMode == .freeTrial,
                   await p.subscription?.isEligibleForIntroOffer == true {
                    switch intro.period.unit {
                    case .day: trial = intro.period.value
                    case .week: trial = intro.period.value * 7
                    case .month: trial = intro.period.value * 30
                    case .year: trial = intro.period.value * 365
                    @unknown default: trial = nil
                    }
                }
                let perWeek = isAnnual ? p.priceFormatStyle.format(p.price / 52) : nil
                out.append(PremiumOffer(id: p.id, isAnnual: isAnnual, price: p.displayPrice, perWeek: perWeek,
                                        trialDays: trial, product: p))
            }
            offers = out
            loadFailed = out.isEmpty
        } catch {
            loadFailed = true
        }
    }

    func purchase(_ offer: PremiumOffer) async {
        message = nil
        if stub {
            isPremium = true
            paywall = nil
            return
        }
        guard let product = offer.product else { return }
        purchasing = true
        defer { purchasing = false }
        do {
            switch try await product.purchase() {
            case .success(let verification):
                if case .verified(let transaction) = verification {
                    await transaction.finish()
                    await refresh()
                    if isPremium {
                        paywall = nil
                        if let days = offer.trialDays { await scheduleTrialReminder(days: days, price: offer.price) }
                    }
                } else {
                    message = "We couldn't verify that purchase. Please try again."
                }
            case .pending:
                message = "Your purchase is waiting for approval."
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            message = "Something went wrong. Please try again."
        }
    }

    func restore() async {
        message = nil
        guard !stub else { return }
        do {
            try await AppStore.sync()
            await refresh()
            if isPremium { paywall = nil } else { message = "No active subscription found for this Apple ID." }
        } catch {
            message = "Couldn't reach the App Store. Please try again."
        }
    }

    /// The honest reminder: a notification the day before the free trial turns into a charge.
    private func scheduleTrialReminder(days: Int, price: String) async {
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
        let content = UNMutableNotificationContent()
        content.title = "Your free trial ends tomorrow"
        content.body = "You'll be charged \(price) a year unless you cancel. Open Rascal to see how."
        let seconds = Double(max(1, days - 1)) * 24 * 3600
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        try? await center.add(UNNotificationRequest(identifier: "rascal.trial-reminder", content: content, trigger: trigger))
    }

    // MARK: Soft paywall rules

    /// The first recipe opened is free; any other one needs Premium.
    func tryOpenRecipe(_ id: String) -> Bool {
        if isPremium { return true }
        if freeRecipeId == nil {
            freeRecipeId = id
            defaults.set(id, forKey: "free.recipe")
            return true
        }
        if freeRecipeId == id { return true }
        paywall = .recipes
        return false
    }

    /// One swap is free.
    func canSwap() -> Bool {
        if isPremium || swapsUsed < 1 { return true }
        paywall = .swaps
        return false
    }

    func recordSwap() {
        guard !isPremium else { return }
        swapsUsed += 1
        defaults.set(swapsUsed, forKey: "free.swaps")
    }

    /// Undo of a swap gives the free swap back (Premium never counted one).
    func refundSwap() {
        guard !isPremium, swapsUsed > 0 else { return }
        swapsUsed -= 1
        defaults.set(swapsUsed, forKey: "free.swaps")
    }

    func canUseGrocery() -> Bool {
        if isPremium { return true }
        paywall = .grocery
        return false
    }
}
