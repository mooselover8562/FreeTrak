//
//  CalorieWidget.swift
//  CalorieWidget
//
//  Created by Luca Petroni on 11/23/26.
//

import WidgetKit
import SwiftUI

// MARK: - Shared data

/// Mirrors `TodaySnapshot` in the app's WidgetSync.swift. Keep the two in sync.
struct TodaySnapshot: Codable {
    var date: Date
    var calories: Int
    var goal: Int
    var protein: Double
    var carbs: Double
    var fat: Double
    // Optional so snapshots written before macro goals existed still decode.
    var proteinGoal: Double?
    var carbsGoal: Double?
    var fatGoal: Double?

    static let appGroup = "group.com.lucapetroni.Calorie"
    static let key = "todaySnapshot"

    static func load() -> TodaySnapshot? {
        guard let data = UserDefaults(suiteName: appGroup)?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(TodaySnapshot.self, from: data)
    }

    /// A fresh day with nothing eaten yet, keeping the user's goal.
    func reset(to date: Date) -> TodaySnapshot {
        TodaySnapshot(date: date, calories: 0, goal: goal, protein: 0, carbs: 0, fat: 0,
                      proteinGoal: proteinGoal, carbsGoal: carbsGoal, fatGoal: fatGoal)
    }

    static let sample = TodaySnapshot(date: .now, calories: 1240, goal: 2000,
                                      protein: 86, carbs: 132, fat: 41,
                                      proteinGoal: 140, carbsGoal: 250, fatGoal: 70)
}

// MARK: - Timeline

struct CalorieEntry: TimelineEntry {
    let date: Date
    let snapshot: TodaySnapshot
    var remaining: Int { snapshot.goal - snapshot.calories }
    var isOver: Bool { remaining < 0 }

    /// Share of the calorie goal eaten.
    var used: Double { snapshot.goal > 0 ? Double(snapshot.calories) / Double(snapshot.goal) : 0 }
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> CalorieEntry {
        CalorieEntry(date: .now, snapshot: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (CalorieEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : currentEntry(at: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CalorieEntry>) -> Void) {
        // The second entry starts the new day from zero, even if the app isn't opened.
        let now = Date.now
        let midnight = Calendar.current.dateInterval(of: .day, for: now)?.end ?? now + 86_400
        let dates = [now, midnight]
        completion(Timeline(entries: dates.map(currentEntry), policy: .atEnd))
    }

    private func currentEntry(at date: Date) -> CalorieEntry {
        let saved = TodaySnapshot.load() ?? TodaySnapshot(date: date, calories: 0, goal: 2000,
                                                          protein: 0, carbs: 0, fat: 0)
        // Totals saved on an earlier day don't count toward today.
        let snapshot = Calendar.current.isDate(saved.date, inSameDayAs: date) ? saved : saved.reset(to: date)
        return CalorieEntry(date: date, snapshot: snapshot)
    }
}

// MARK: - Widget

struct CalorieWidget: Widget {
    let kind: String = "CalorieWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            CleanWidgetView(entry: entry)
        }
        .configurationDisplayName("Daily Calories")
        .description("Calories left today, with your macros in the wide size.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

#Preview(as: .systemSmall) {
    CalorieWidget()
} timeline: {
    CalorieEntry(date: .now, snapshot: .sample)
}

#Preview(as: .systemMedium) {
    CalorieWidget()
} timeline: {
    CalorieEntry(date: .now, snapshot: .sample)
}
