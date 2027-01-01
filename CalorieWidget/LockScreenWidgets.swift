//
//  LockScreenWidgets.swift
//  CalorieWidget
//

import WidgetKit
import SwiftUI

// Lock screen widgets. Each is its own widget kind so all three show up as separate
// choices in the lock screen widget picker. They share the home screen widget's timeline.
// The lock screen drops colors, so everything is a shade of white.

/// The app's calorie dots in lock screen shades.
private struct LockDots: View {
    let entry: CalorieEntry
    let columns: Int
    let rows: Int

    var body: some View {
        DotGauge(used: entry.used, columns: columns, rows: rows,
                 lit: .white, unlit: .white.opacity(0.3), marker: .white)
            .widgetAccentable()
    }
}

// MARK: - Dots (small circle)

struct LockDotsWidget: Widget {
    var body: some WidgetConfiguration {
        // The kind keeps its first name so widgets already on lock screens stay there.
        StaticConfiguration(kind: "LockRingsWidget", provider: Provider()) { entry in
            LockDotsView(entry: entry)
                .containerBackground(Color.clear, for: .widget)
        }
        .configurationDisplayName("Calorie Dots")
        .description("Calories left today, as dots.")
        .supportedFamilies([.accessoryCircular])
    }
}

struct LockDotsView: View {
    let entry: CalorieEntry

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            LockDots(entry: entry, columns: 4, rows: 4).padding(14)
        }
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
            VStack(spacing: -1) {
                Text(abs(entry.remaining).formatted())
                    .font(.system(size: 20, weight: .bold))
                    .tracking(-0.6)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .widgetAccentable()
                Text(entry.isOver ? "over" : "left")
                    .font(.system(size: 11, weight: .semibold))
                    .opacity(0.7)
            }
            .padding(.horizontal, 6)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(entry.accessibilitySummary)
    }
}

// MARK: - Number and dots (rectangle)

struct LockSummaryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LockSummaryWidget", provider: Provider()) { entry in
            LockSummaryView(entry: entry)
                .containerBackground(Color.clear, for: .widget)
        }
        .configurationDisplayName("Calories and Dots")
        .description("Calories left today, as a number above the dots.")
        .supportedFamilies([.accessoryRectangular])
    }
}

struct LockSummaryView: View {
    let entry: CalorieEntry

    /// Just the number while there are calories left, like the home screen widget.
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(abs(entry.remaining).formatted())
                    .font(.system(size: 30, weight: .bold))
                    .tracking(-1)
                    .widgetAccentable()
                if entry.isOver {
                    Text("over").font(.system(size: 15, weight: .semibold)).opacity(0.7)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            LockDots(entry: entry, columns: 20, rows: 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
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

#Preview("Dots", as: .accessoryCircular) {
    LockDotsWidget()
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
