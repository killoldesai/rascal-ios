import Foundation
import Observation
import UserNotifications

/// Small preferences from the Me screen, kept on the phone.
@MainActor
@Observable
final class AppSettings {
    private(set) var calmMode: Bool
    private(set) var remindersOn: Bool
    /// The one-time hint on the Plan screen about swapping and locking dinners.
    private(set) var planHintSeen: Bool
    var reminderMessage: String?

    private let defaults = UserDefaults.standard

    init() {
        if ProcessInfo.processInfo.arguments.contains("-reset-state") {
            defaults.removeObject(forKey: "settings.calm")
            defaults.removeObject(forKey: "settings.reminders")
            defaults.removeObject(forKey: "settings.planHintSeen")
        }
        calmMode = defaults.bool(forKey: "settings.calm")
        remindersOn = defaults.bool(forKey: "settings.reminders")
        // App Store screenshots and animation probes run with -still: no hints in those.
        planHintSeen = defaults.bool(forKey: "settings.planHintSeen")
            || ProcessInfo.processInfo.arguments.contains("-still")
    }

    func markPlanHintSeen() {
        planHintSeen = true
        defaults.set(true, forKey: "settings.planHintSeen")
    }

    /// Calm mode: Rascal holds still.
    func setCalm(_ on: Bool) {
        calmMode = on
        defaults.set(on, forKey: "settings.calm")
    }

    /// Two gentle nudges: Sunday morning to plan, and 4pm to cook. Off removes both.
    func setReminders(_ on: Bool) async {
        reminderMessage = nil
        let center = UNUserNotificationCenter.current()
        guard on else {
            center.removePendingNotificationRequests(withIdentifiers: ["rascal.remind.sunday", "rascal.remind.tonight"])
            remindersOn = false
            defaults.set(false, forKey: "settings.reminders")
            return
        }
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else {
            reminderMessage = "Allow notifications for Rascal in the Settings app to get reminders."
            remindersOn = false
            defaults.set(false, forKey: "settings.reminders")
            return
        }
        func request(_ id: String, title: String, body: String, weekday: Int?, hour: Int) -> UNNotificationRequest {
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            var when = DateComponents()
            when.hour = hour
            when.minute = 0
            if let weekday { when.weekday = weekday }
            return UNNotificationRequest(identifier: id, content: content,
                                         trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: true))
        }
        try? await center.add(request("rascal.remind.sunday", title: "Plan the week?",
                                      body: "A fresh week of cheap dinners is one tap away.", weekday: 1, hour: 11))
        try? await center.add(request("rascal.remind.tonight", title: "What's for dinner?",
                                      body: "Open Rascal to see tonight's pick.", weekday: nil, hour: 16))
        remindersOn = true
        defaults.set(true, forKey: "settings.reminders")
    }
}
