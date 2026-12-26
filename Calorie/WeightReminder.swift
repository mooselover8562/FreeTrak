//
//  WeightReminder.swift
//  Calorie
//

import SwiftUI
import UserNotifications

/// A repeating local notification reminding the user to log their weight.
enum WeightReminder {
    private static let identifier = "nightlyWeightReminder"

    /// Returns false if the user declined notification permission.
    static func schedule(hour: Int, minute: Int) async -> Bool {
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return false }

        let content = UNMutableNotificationContent()
        content.title = "Time to weigh in"
        content.body = "Log tonight's weight to keep your trend up to date."
        content.sound = .default

        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)

        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        try? await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
        return true
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
    }
}

struct WeightReminderSection: View {
    @AppStorage("weightReminder.enabled") private var enabled = false
    @AppStorage("weightReminder.minutes") private var minutesAfterMidnight = 21 * 60
    @State private var permissionDenied = false

    private var time: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: minutesAfterMidnight / 60,
                                  minute: minutesAfterMidnight % 60, second: 0, of: .now) ?? .now
        } set: { newValue in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: newValue)
            minutesAfterMidnight = (parts.hour ?? 21) * 60 + (parts.minute ?? 0)
        }
    }

    var body: some View {
        Section {
            Toggle("Nightly reminder", isOn: $enabled)
                .onChange(of: enabled) { apply() }
                .onChange(of: minutesAfterMidnight) { apply() }
            if enabled {
                DatePicker("Time", selection: time, displayedComponents: .hourAndMinute)
            }
        } footer: {
            if permissionDenied {
                Text("Notifications are off for FreeTrak. Turn them on in the Settings app to get reminders.")
            }
        }
    }

    private func apply() {
        guard enabled else {
            WeightReminder.cancel()
            return
        }
        Task {
            let granted = await WeightReminder.schedule(hour: minutesAfterMidnight / 60,
                                                        minute: minutesAfterMidnight % 60)
            permissionDenied = !granted
            if !granted { enabled = false }
        }
    }
}
