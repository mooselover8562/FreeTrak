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
    var progress: Double {
        snapshot.goal > 0 ? min(Double(snapshot.calories) / Double(snapshot.goal), 1) : 0
    }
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
        completion(context.isPreview ? placeholder(in: context) : currentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CalorieEntry>) -> Void) {
        let now = Date.now
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))!
        let current = currentEntry(at: now)

        // Show today's totals now, then reset to zero at midnight even if the app isn't opened.
        let midnight = CalorieEntry(date: tomorrow, snapshot: current.snapshot.reset(to: tomorrow))
        completion(Timeline(entries: [current, midnight], policy: .atEnd))
    }

    private func currentEntry(at date: Date = .now) -> CalorieEntry {
        let saved = TodaySnapshot.load() ?? TodaySnapshot(date: date, calories: 0, goal: 2000,
                                                          protein: 0, carbs: 0, fat: 0)
        // Totals saved on an earlier day don't count toward today.
        let snapshot = Calendar.current.isDate(saved.date, inSameDayAs: date) ? saved : saved.reset(to: date)
        return CalorieEntry(date: date, snapshot: snapshot)
    }
}

// MARK: - Theme (mirrors Theme.swift in the app)

enum WidgetTheme {
    static let ink = Color(hex: 0x1C1C1E)
    static let muted = Color(hex: 0x808A99)
    static let calories = Color(hex: 0x2F7BFF)
    static let protein = Color(hex: 0x5EE3FF)
    static let carbs = Color(hex: 0x6E6BFF)
    static let carbsText = Color(hex: 0x8E8BFF)
    static let fat = Color(hex: 0xB9C4FF)
    static let over = Color(hex: 0xFF9F43)
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

struct RingValue {
    var progress: Double
    var color: Color
}

/// Concentric rings, outermost first. Mirrors MacroRings in the app.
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

// MARK: - Views

struct SmallCalorieView: View {
    let entry: CalorieEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Three rings fit the small size; fat is on the medium widget and in the app.
            MacroRings(rings: Array(entry.rings.prefix(3)), lineWidth: 11)
                .frame(width: 76, height: 76)
            Spacer(minLength: 4)
            Text("\(abs(entry.remaining))")
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(entry.isOver ? WidgetTheme.over : .white)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Text(entry.isOver ? "kcal over" : "kcal left")
                .font(.caption2)
                .foregroundStyle(WidgetTheme.muted)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

struct MediumCalorieView: View {
    let entry: CalorieEntry

    var body: some View {
        HStack(spacing: 16) {
            MacroRings(rings: entry.rings, lineWidth: 10)
                .frame(width: 118, height: 118)

            VStack(alignment: .leading, spacing: 2) {
                Text("\(abs(entry.remaining))")
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(entry.isOver ? WidgetTheme.over : .white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(entry.isOver ? "kcal over \(entry.snapshot.goal)" : "kcal left of \(entry.snapshot.goal)")
                    .font(.caption2)
                    .foregroundStyle(WidgetTheme.muted)
                    .padding(.bottom, 8)
                HStack(spacing: 12) {
                    MacroValue(label: "P", grams: entry.snapshot.protein, color: WidgetTheme.protein)
                    MacroValue(label: "C", grams: entry.snapshot.carbs, color: WidgetTheme.carbsText)
                    MacroValue(label: "F", grams: entry.snapshot.fat, color: WidgetTheme.fat)
                }
            }
            Spacer(minLength: 0)
        }
    }
}

struct MacroValue: View {
    let label: String
    let grams: Double
    let color: Color

    var body: some View {
        Text("\(label) \(Int(grams.rounded()))")
            .font(.system(.caption, design: .rounded).weight(.semibold))
            .foregroundStyle(color)
    }
}

struct CalorieWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CalorieEntry

    var body: some View {
        switch family {
        case .systemMedium: MediumCalorieView(entry: entry)
        default: SmallCalorieView(entry: entry)
        }
    }
}

// MARK: - Widget

struct CalorieWidget: Widget {
    let kind: String = "CalorieWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            CalorieWidgetEntryView(entry: entry)
                .containerBackground(WidgetTheme.ink, for: .widget)
        }
        .configurationDisplayName("Daily Calories")
        .description("See how close you are to today's calorie goal.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

#Preview(as: .systemSmall) {
    CalorieWidget()
} timeline: {
    CalorieEntry(date: .now, snapshot: .sample)
    CalorieEntry(date: .now, snapshot: TodaySnapshot(date: .now, calories: 2240, goal: 2000,
                                                     protein: 120, carbs: 210, fat: 80,
                                                     proteinGoal: 140, carbsGoal: 250, fatGoal: 70))
}

#Preview(as: .systemMedium) {
    CalorieWidget()
} timeline: {
    CalorieEntry(date: .now, snapshot: .sample)
}
