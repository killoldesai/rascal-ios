import SwiftUI
import RascalPlanner

/// Every dinner cooked: how the week went.
struct WeekCompleteView: View {
    @Environment(PlanStore.self) private var store
    var onNextWeek: () -> Void
    var onReceipt: () -> Void
    var onHome: () -> Void

    private var plan: Plan? { store.plan }
    private var cookedCount: Int { plan?.meals.filter { store.cooked.contains($0.recipeId) }.count ?? 0 }
    private var total: Int { plan?.meals.count ?? 0 }
    private var underBudget: Double {
        guard let plan, let b = plan.budget else { return 0 }
        return max(0, b - plan.weekMid)
    }
    private var clean: Bool { plan.map { p in p.budget.map { p.weekMid <= $0 } ?? true } ?? true }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                RascalAnimation(loop: "happy-dance", height: 190)
                Text("Week of \(Date().formatted(.dateTime.month(.abbreviated).day()))")
                    .font(.rascal(15, .heavy))
                Text(clean ? "Clean heist!" : "Week pulled off!")
                    .font(.rascal(36))
                    .accessibilityIdentifier("week.title")

                HStack(spacing: 10) {
                    stat("\(cookedCount)/\(total)", "dinners", fill: Theme.sky, id: "week.dinners")
                    stat(underBudget > 0 ? "$\(Int(underBudget.rounded()))" : "On", underBudget > 0 ? "under budget" : "budget",
                         fill: Theme.grape, id: "week.budget")
                    stat("\(store.underBudgetStreak) wk", "streak", fill: Theme.coral, id: "week.streak")
                }

                Text(store.stashedTotal > 0
                     ? "Rascal is full. The Stash is now $\(Int(store.stashedTotal.rounded()))."
                     : "Rascal is full. Scan your receipt to start the Stash.")
                    .font(.rascal(16, .semibold))
                    .multilineTextAlignment(.center)

                VStack(spacing: 12) {
                    Button("Plan next week", action: onNextWeek)
                        .buttonStyle(ChunkyButtonStyle(fill: Theme.ink, text: .white, shade: Color(hex: 0x0B0F1A)))
                        .accessibilityIdentifier("week.next")
                    HStack(spacing: 12) {
                        ShareLink(item: "I cooked \(cookedCount) of \(total) dinners this week with Rascal"
                                  + (underBudget > 0 ? " and came in $\(Int(underBudget.rounded())) under budget." : ".")) {
                            Text("Share my week")
                                .font(.rascal(17, .heavy))
                                .frame(maxWidth: .infinity, minHeight: 56)
                                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.white))
                        }
                        .accessibilityIdentifier("week.share")
                        Button("Add receipt", action: onReceipt)
                            .font(.rascal(17, .heavy))
                            .frame(maxWidth: .infinity, minHeight: 56)
                            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.white.opacity(0.35)))
                            .accessibilityIdentifier("week.receipt")
                    }
                    Button("Back home", action: onHome)
                        .font(.rascal(15, .heavy))
                        .accessibilityIdentifier("week.home")
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.mint.ignoresSafeArea())
    }

    private func stat(_ big: String, _ small: String, fill: Color, id: String) -> some View {
        VStack(spacing: 2) {
            Text(big).font(.rascal(26)).minimumScaleFactor(0.7).lineLimit(1)
                .accessibilityIdentifier(id)
            Text(small).font(.rascal(13, .heavy))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(fill))
        .foregroundStyle(.white)
    }
}
