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
    /// Changes every hour.
    var theme: CartoonTheme { .forHour(of: date) }
    /// Share of the day's calories still to eat.
    var left: Double { snapshot.goal > 0 ? Double(remaining) / Double(snapshot.goal) : 0 }
    var remaining: Int { snapshot.goal - snapshot.calories }
    var isOver: Bool { remaining < 0 }

    /// Calories, protein, carbs, fat: outermost first.
    var rings: [RingValue] {
        let s = snapshot
        let kcal = Double(max(s.goal, 1))
        func ratio(_ value: Double, _ goal: Double?, fallbackShare: Double, kcalPerGram: Double) -> Double {
            let target = goal ?? kcal * fallbackShare / kcalPerGram
            return target > 0 ? value / target : 0
        }
        return [
            RingValue(progress: Double(s.calories) / kcal, color: isOver ? WidgetTheme.over : WidgetTheme.calories),
            RingValue(progress: ratio(s.protein, s.proteinGoal, fallbackShare: 0.25, kcalPerGram: 4),
                      color: WidgetTheme.protein),
            RingValue(progress: ratio(s.carbs, s.carbsGoal, fallbackShare: 0.45, kcalPerGram: 4),
                      color: WidgetTheme.carbs),
            RingValue(progress: ratio(s.fat, s.fatGoal, fallbackShare: 0.30, kcalPerGram: 9),
                      color: WidgetTheme.fat),
        ]
    }
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> CalorieEntry {
        CalorieEntry(date: .now, snapshot: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (CalorieEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : currentEntry(at: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CalorieEntry>) -> Void) {
        // One entry an hour, each with the next picture. Hours after midnight start from zero,
        // even if the app isn't opened.
        let calendar = Calendar.current
        let now = Date.now
        let hour = calendar.dateInterval(of: .hour, for: now)?.start ?? now
        let dates = [now] + (1...12).compactMap { calendar.date(byAdding: .hour, value: $0, to: hour) }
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

// MARK: - Lock screen rings

enum WidgetTheme {
    static let calories = Color(hex: 0x2F7BFF)
    static let protein = Color(hex: 0x5EE3FF)
    static let carbs = Color(hex: 0x6E6BFF)
    static let fat = Color(hex: 0xB9C4FF)
    static let over = Color(hex: 0xFF9F43)
}

struct RingValue {
    var progress: Double
    var color: Color
}

/// Concentric rings, outermost first.
struct MacroRings: View {
    let rings: [RingValue]
    var lineWidth: CGFloat = 10
    var spacing: CGFloat = 2

    var body: some View {
        ZStack {
            ForEach(Array(rings.enumerated()), id: \.offset) { index, ring in
                let progress = max(ring.progress, 0)
                let style = StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                ZStack {
                    Circle().stroke(ring.color.opacity(0.2), lineWidth: lineWidth)
                    Circle().trim(from: 0, to: min(progress, 1)).stroke(ring.color, style: style)
                    if progress > 1 {
                        Circle().trim(from: 0, to: min(progress - 1, 1))
                            .stroke(ring.color.mix(with: .white, by: 0.45), style: style)
                    }
                }
                .rotationEffect(.degrees(-90))
                .padding(CGFloat(index) * (lineWidth + spacing) + lineWidth / 2)
                .widgetAccentable()
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

// MARK: - Widget

struct CalorieWidget: Widget {
    let kind: String = "CalorieWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            CartoonWidgetView(entry: entry)
                .widgetURL(entry.theme.url)
        }
        .configurationDisplayName("Daily Calories")
        .description("Calories left today, with a new picture every hour.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

#Preview(as: .systemSmall) {
    CalorieWidget()
} timeline: {
    for hour in 0..<5 { CalorieEntry(date: .now + Double(hour) * 3600, snapshot: .sample) }
}

#Preview(as: .systemMedium) {
    CalorieWidget()
} timeline: {
    for hour in 0..<5 { CalorieEntry(date: .now + Double(hour) * 3600, snapshot: .sample) }
}

#Preview(as: .systemLarge) {
    CalorieWidget()
} timeline: {
    for hour in 0..<5 { CalorieEntry(date: .now + Double(hour) * 3600, snapshot: .sample) }
}
