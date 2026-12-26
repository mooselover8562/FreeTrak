//
//  WidgetSync.swift
//  Calorie
//

import Foundation
import WidgetKit

/// Today's totals as shown by the home screen widget. The widget target has a matching copy.
struct TodaySnapshot: Codable, Equatable {
    var date: Date
    var calories: Int
    var goal: Int
    var protein: Double
    var carbs: Double
    var fat: Double
    var proteinGoal: Double
    var carbsGoal: Double
    var fatGoal: Double
}

/// Writes today's totals to the shared App Group so the widget can read them, then refreshes it.
enum WidgetSync {
    static let appGroup = "group.com.lucapetroni.Calorie"
    static let snapshotKey = "todaySnapshot"

    static func update(_ snapshot: TodaySnapshot) {
        guard let defaults = UserDefaults(suiteName: appGroup),
              let data = try? JSONEncoder().encode(snapshot) else { return }
        if defaults.data(forKey: snapshotKey) == data { return }
        defaults.set(data, forKey: snapshotKey)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
