//
//  DayLog.swift
//  Calorie
//

import SwiftUI

extension EnvironmentValues {
    /// The day new food entries go to: today, unless the user is looking at a past day.
    @Entry var logDay: Date = .now
}

extension Date {
    /// Now for today; otherwise the chosen day at the current time of day.
    static func logTimestamp(for day: Date) -> Date {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return .now }
        let time = calendar.dateComponents([.hour, .minute], from: .now)
        return calendar.date(bySettingHour: time.hour ?? 12, minute: time.minute ?? 0,
                             second: 0, of: day) ?? day
    }

    /// "Today", "Yesterday", or "Mon, Nov 24".
    var dayTitle: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(self) { return "Today" }
        if calendar.isDateInYesterday(self) { return "Yesterday" }
        return formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }
}
