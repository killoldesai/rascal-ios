import SwiftUI
import RascalPlanner

/// Home: how the week is going and what's cooking next.
struct StashView: View {
    @Environment(PlanStore.self) private var store
    var onCook: (Int) -> Void
    var onWeek: () -> Void
    var onGrocery: () -> Void
    var onPantry: () -> Void
    var onReceipt: () -> Void
    var onWeekComplete: () -> Void
    var onMe: () -> Void

    private let days = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                if let plan = store.plan {
                    progressCard(plan)
                    if let next = store.nextUp {
                        nextUpCard(next.index, next.meal)
                    } else {
                        allDoneCard
                    }
                    weekCard(plan)
                    if store.stashedTotal > 0 { stashCard }
                    HStack(spacing: 12) {
                        Button("See the week", action: onWeek)
                            .buttonStyle(ChunkyButtonStyle(fill: .white, shade: Theme.sunshineShade))
                            .accessibilityIdentifier("stash.week")
                        Button("Grocery list", action: onGrocery)
                            .buttonStyle(ChunkyButtonStyle(fill: Theme.mint, shade: Theme.mintShade))
                            .accessibilityIdentifier("stash.grocery")
                    }
                    Button("Scan receipt", action: onReceipt)
                        .buttonStyle(ChunkyButtonStyle(fill: Theme.coral, shade: Theme.coralShade))
                        .accessibilityIdentifier("stash.receipt")
                    Button("My kitchen shelf", action: onPantry)
                        .buttonStyle(ChunkyButtonStyle(fill: Theme.teal, shade: Theme.tealShade))
                        .accessibilityIdentifier("stash.pantry")
                    Button("Me & settings", action: onMe)
                        .font(.rascal(15, .heavy))
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("stash.me")
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.sunshine.ignoresSafeArea())
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("This week").font(.rascal(14, .heavy)).foregroundStyle(Color(hex: 0x7A5A00))
                Text("Hey, heist crew")
                    .font(.rascal(30))
                    .accessibilityIdentifier("stash.title")
            }
            Spacer()
            RascalAnimation(loop: store.cooked.isEmpty ? "idle" : "belly-pat", height: 100)
        }
    }

    private func progressCard(_ plan: Plan) -> some View {
        let total = plan.meals.count
        let done = plan.meals.filter { store.cooked.contains($0.recipeId) }.count
        return VStack(alignment: .leading, spacing: 10) {
            Text("\(done) of \(total) dinners pulled off")
                .font(.rascal(20))
                .accessibilityIdentifier("stash.progress")
            HStack(spacing: 6) {
                ForEach(0..<max(total, 1), id: \.self) { i in
                    Capsule().fill(i < done ? Theme.mintShade : Color(hex: 0xFFF1C7)).frame(height: 10)
                }
            }
            Text("Each dinner you cook fills Rascal up.")
                .font(.rascal(14, .semibold))
                .foregroundStyle(Theme.inkSoft)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(.white))
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.sunshineShade).offset(y: 5))
    }

    private func nextUpCard(_ index: Int, _ meal: PlanMeal) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("UP NEXT · \(days[index % days.count].uppercased())")
                .font(.rascal(13, .heavy))
                .foregroundStyle(Color(hex: 0x7A5A00))
            Text(meal.title)
                .font(.rascal(24))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("stash.next.title")
            Text("\(meal.minutes) min · $\(String(format: "%.2f", meal.cost)) · \(meal.cuisine)")
                .font(.rascal(15, .semibold))
                .foregroundStyle(Theme.inkSoft)
            Button("Cook it") { onCook(index) }
                .buttonStyle(ChunkyButtonStyle(fill: Theme.ink, text: .white, shade: Color(hex: 0x0B0F1A)))
                .padding(.top, 4)
                .accessibilityIdentifier("stash.cook")
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(.white))
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Theme.sunshineShade).offset(y: 6))
    }

    private var allDoneCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            RascalAnimation(loop: "happy-dance", height: 150)
                .frame(maxWidth: .infinity)
            Text("Week pulled off!")
                .font(.rascal(26))
                .accessibilityIdentifier("stash.alldone")
            Text("Every dinner is cooked. Ready for the next heist?")
                .font(.rascal(16, .semibold))
            Button("How the week went", action: onWeekComplete)
                .buttonStyle(ChunkyButtonStyle(fill: Theme.mint, shade: Theme.mintShade))
                .accessibilityIdentifier("stash.weekdone")
            Button("Plan a new week") {
                store.makePlan()
                onWeek()
            }
            .buttonStyle(ChunkyButtonStyle(fill: Theme.ink, text: .white, shade: Color(hex: 0x0B0F1A)))
            .accessibilityIdentifier("stash.newweek")
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(.white))
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Theme.sunshineShade).offset(y: 6))
    }

    private var stashCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("THE STASH").font(.rascal(13, .heavy)).foregroundStyle(Color(hex: 0x7A5A00))
            Text("$\(Int(store.stashedTotal.rounded()))")
                .font(.rascal(34))
                .accessibilityIdentifier("stash.stashtotal")
            Text("kept compared with your plans")
                .font(.rascal(15, .semibold))
                .foregroundStyle(Theme.inkSoft)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(hex: 0xFFF1C7)))
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.sunshineShade).offset(y: 5))
    }

    private func weekCard(_ plan: Plan) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("THIS WEEK").font(.rascal(13, .heavy)).foregroundStyle(Color(hex: 0x7A5A00))
            Text("$\(Int(plan.weekMid.rounded()))")
                .font(.rascal(34))
                .accessibilityIdentifier("stash.cost")
            Text(plan.budget.map { "of $\(Int($0)) dinner budget" } ?? "this week's dinners")
                .font(.rascal(15, .semibold))
                .foregroundStyle(Theme.inkSoft)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(.white))
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.sunshineShade).offset(y: 5))
    }
}
