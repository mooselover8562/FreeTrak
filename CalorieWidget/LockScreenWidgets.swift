//
//  LockScreenWidgets.swift
//  CalorieWidget
//

import WidgetKit
import SwiftUI

// Lock screen widgets. Each is its own widget kind so all three show up as separate
// choices in the lock screen widget picker. They share the home screen widget's timeline.

// MARK: - Rings (small circle)

struct LockRingsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LockRingsWidget", provider: Provider()) { entry in
            LockRingsView(entry: entry)
                .containerBackground(Color.clear, for: .widget)
        }
        .configurationDisplayName("Rings")
        .description("Your calorie, protein and carb rings.")
        .supportedFamilies([.accessoryCircular])
    }
}

struct LockRingsView: View {
    let entry: CalorieEntry

    var body: some View {
        // Three rings read better than four at this size.
        MacroRings(rings: Array(entry.rings.prefix(3)), lineWidth: 6, spacing: 1.5)
            .padding(2)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(entry.accessibilitySummary)
    }
}

// MARK: - Calories left (small circle)

struct LockCaloriesWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LockCaloriesWidget", provider: Provider()) { entry in
            LockCaloriesView(entry: entry)
                .containerBackground(Color.clear, for: .widget)
        }
        .configurationDisplayName("Calories Left")
        .description("How many calories you have left today.")
        .supportedFamilies([.accessoryCircular])
    }
}

struct LockCaloriesView: View {
    let entry: CalorieEntry

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: -2) {
                Text("\(abs(entry.remaining))")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .widgetAccentable()
                Text(entry.isOver ? "OVER" : "LEFT")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 6)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(entry.accessibilitySummary)
    }
}

// MARK: - Rings and calories left (rectangle)

struct LockSummaryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LockSummaryWidget", provider: Provider()) { entry in
            LockSummaryView(entry: entry)
                .containerBackground(Color.clear, for: .widget)
        }
        .configurationDisplayName("Rings and Calories")
        .description("Your rings and calories left, side by side.")
        .supportedFamilies([.accessoryRectangular])
    }
}

struct LockSummaryView: View {
    let entry: CalorieEntry

    var body: some View {
        HStack(spacing: 10) {
            MacroRings(rings: entry.rings, lineWidth: 5, spacing: 1.5)
            VStack(alignment: .leading, spacing: 0) {
                Text("\(abs(entry.remaining))")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .widgetAccentable()
                Text(entry.isOver ? "kcal over" : "kcal left")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(entry.accessibilitySummary)
    }
}

extension CalorieEntry {
    var accessibilitySummary: String {
        isOver ? "\(abs(remaining)) calories over your goal"
               : "\(remaining) of \(snapshot.goal) calories left"
    }
}

#Preview("Rings", as: .accessoryCircular) {
    LockRingsWidget()
} timeline: {
    CalorieEntry(date: .now, snapshot: .sample)
}

#Preview("Calories", as: .accessoryCircular) {
    LockCaloriesWidget()
} timeline: {
    CalorieEntry(date: .now, snapshot: .sample)
}

#Preview("Summary", as: .accessoryRectangular) {
    LockSummaryWidget()
} timeline: {
    CalorieEntry(date: .now, snapshot: .sample)
}
