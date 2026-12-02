import SwiftUI
import UIKit
import UserNotifications
import RascalPlanner

/// Cook mode: one step at a time, big text, timers, and the screen stays awake.
struct CookView: View {
    @Environment(PlanStore.self) private var store
    let index: Int
    var onExit: () -> Void
    var onDone: () -> Void

    @State private var step = 0
    @State private var timerEnds: [Int: Date] = [:]       // step -> when its timer finishes
    @State private var finished: Set<Int> = []
    @State private var hop = 0

    private var meal: PlanMeal? {
        guard let plan = store.plan, plan.meals.indices.contains(index) else { return nil }
        return plan.meals[index]
    }

    var body: some View {
        Group {
            if let meal, let recipe = store.rendered(meal), !recipe.steps.isEmpty {
                content(meal, recipe)
            } else {
                VStack(spacing: 16) {
                    Text("This recipe's steps aren't in the app data yet.")
                        .font(.rascal(18, .semibold))
                    Button("Close", action: onExit).buttonStyle(ChunkyButtonStyle(shade: Theme.coralShade))
                }
                .padding(24)
            }
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.coral.ignoresSafeArea())
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }       // hands are messy: don't dim the screen
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private func content(_ meal: PlanMeal, _ recipe: RenderedRecipe) -> some View {
        let count = recipe.steps.count
        let current = recipe.steps[min(step, count - 1)]
        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button(action: onExit) {
                    Image(systemName: "xmark")
                        .font(.system(size: 18, weight: .heavy))
                        .frame(width: 44, height: 44)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.white))
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.coralShade).offset(y: 3))
                }
                .accessibilityLabel("Exit cook mode")
                .accessibilityIdentifier("cook.close")

                HStack(spacing: 5) {
                    ForEach(0..<count, id: \.self) { k in
                        Capsule().fill(k <= step ? .white : .white.opacity(0.4)).frame(height: 8)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Step \(step + 1) of \(count)")

                Text("\(step + 1)/\(count)").font(.rascal(14, .heavy))
            }
            .padding(.top, 8)

            Text("\(recipe.title) · screen stays awake")
                .font(.rascal(14, .heavy))
                .foregroundStyle(Color(hex: 0x5A1F0A))
                .lineLimit(1)
                .padding(.top, 14)

            ScrollView {
            VStack(spacing: 0) {
            Image("RascalMaster")
                .resizable()
                .scaledToFit()
                .frame(height: 150)
                .scaleEffect(hop % 2 == 0 ? 1.0 : 1.04)
                .animation(.spring(response: 0.3, dampingFraction: 0.5), value: hop)
                .padding(.vertical, 8)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 14) {
                Text("STEP \(step + 1)")
                    .font(.rascal(14, .heavy))
                    .foregroundStyle(Color(hex: 0xB04A26))
                Text(current.text)
                    .font(.rascal(22, .semibold))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("cook.step")
                if let minutes = current.timerMinutes { timerControl(minutes) }
            }
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(.white))
            .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Theme.coralShade).offset(y: 6))
            .padding(.bottom, 8)
            }
            }
            .scrollIndicators(.hidden)

            HStack(spacing: 10) {
                Button("Back") { go(step - 1, of: count) }
                    .buttonStyle(ChunkyButtonStyle(shade: Theme.coralShade))
                    .disabled(step == 0)
                    .opacity(step == 0 ? 0.5 : 1)
                    .frame(width: 110)
                    .accessibilityIdentifier("cook.back")
                if step == count - 1 {
                    Button("I cooked it!") {
                        store.markCooked(meal.recipeId)
                        onDone()
                    }
                    .buttonStyle(ChunkyButtonStyle(fill: Theme.ink, text: .white, shade: Color(hex: 0x0B0F1A)))
                    .frame(maxWidth: .infinity)
                    .layoutPriority(1)
                    .accessibilityIdentifier("cook.done")
                } else {
                    Button("Next step") { go(step + 1, of: count) }
                        .buttonStyle(ChunkyButtonStyle(fill: Theme.ink, text: .white, shade: Color(hex: 0x0B0F1A)))
                        .layoutPriority(1)
                        .accessibilityIdentifier("cook.next")
                }
            }
            .padding(.bottom, 12)
        }
        .padding(.horizontal, 20)
    }

    private func go(_ target: Int, of count: Int) {
        step = max(0, min(count - 1, target))
        hop += 1
    }

    // MARK: Timer

    @ViewBuilder
    private func timerControl(_ minutes: Int) -> some View {
        if let end = timerEnds[step] {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let left = max(0, Int(end.timeIntervalSince(context.date).rounded(.up)))
                HStack(spacing: 8) {
                    Image(systemName: left == 0 ? "bell.fill" : "timer")
                    Text(left == 0 ? "Time's up!" : String(format: "%d:%02d left", left / 60, left % 60))
                        .monospacedDigit()
                }
                .font(.rascal(16, .heavy))
                .padding(.horizontal, 16)
                .frame(height: 48)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(hex: 0xFFF0EA)))
                .sensoryFeedback(.success, trigger: finished.contains(step))
                .accessibilityIdentifier("cook.timer.running")
            }
        } else {
            Button { startTimer(minutes) } label: {
                HStack(spacing: 8) {
                    Image(systemName: "timer")
                    Text("Start \(minutes)-min timer")
                }
                .font(.rascal(16, .heavy))
                .padding(.horizontal, 16)
                .frame(height: 48)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(hex: 0xFFF0EA)))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("cook.timer")
        }
    }

    private func startTimer(_ minutes: Int) {
        let seconds = Double(minutes * 60)
        let forStep = step
        timerEnds[forStep] = Date().addingTimeInterval(seconds)
        Task {
            try? await Task.sleep(for: .seconds(seconds))
            finished.insert(forStep)
        }
        // If Rascal is in the background when the timer ends, a notification says so.
        let title = meal?.title ?? "Dinner"
        Task {
            let center = UNUserNotificationCenter.current()
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
            let content = UNMutableNotificationContent()
            content.title = "Timer's up"
            content.body = "Check on \(title)."
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, seconds), repeats: false)
            try? await center.add(UNNotificationRequest(identifier: "rascal.cook.\(forStep)", content: content, trigger: trigger))
        }
    }
}
