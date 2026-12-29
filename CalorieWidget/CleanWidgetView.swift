//
//  CleanWidgetView.swift
//  CalorieWidget
//
//  The home screen widgets: the app's big number, calorie bar and macro rings on a plain card.
//

import WidgetKit
import SwiftUI

struct CleanWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    let entry: CalorieEntry

    /// Tinted and clear home screens drop the colors, so everything turns to shades of white.
    private var isFullColor: Bool { renderingMode == .fullColor }
    private var ink: Color { isFullColor ? Clean.ink : .white }
    private var dim: Color { isFullColor ? Clean.dim : .white.opacity(0.7) }
    private var track: Color { isFullColor ? Clean.soft : .white.opacity(0.25) }
    private var countColor: Color { isFullColor && entry.isOver ? Clean.alert : ink }
    private var used: Double { entry.snapshot.goal > 0 ? Double(entry.snapshot.calories) / Double(entry.snapshot.goal) : 0 }

    var body: some View {
        Group {
            switch family {
            case .systemMedium: medium
            default: calories(number: 50, bar: 10)
            }
        }
        .padding(18)
        .foregroundStyle(ink)
        // The layout is a fixed picture, so its lettering keeps one size.
        .dynamicTypeSize(.large)
        .containerBackground(Clean.panel, for: .widget)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(entry.accessibilitySummary)
    }

    // MARK: Sizes

    private var medium: some View {
        HStack(spacing: 24) {
            calories(number: 56, bar: 11)
            VStack(spacing: 0) {
                ForEach(entry.macros) { macro in
                    HStack(spacing: 10) {
                        ring(macro, lineWidth: 4.5).frame(width: 30, height: 30)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(macro.name).font(.system(size: 12, weight: .medium)).foregroundStyle(dim)
                            grams(macro, size: 16, unit: 12)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(maxHeight: .infinity)
                }
            }
            .frame(width: 112)
        }
    }

    // MARK: Pieces

    /// Just the number while there are calories left, centered above the bar. Over the goal, a line says so.
    private func calories(number: CGFloat, bar: CGFloat) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                Text(abs(entry.remaining).formatted())
                    .font(.system(size: entry.isOver ? number * 0.82 : number, weight: .bold))
                    .tracking(-number * 0.035)
                    .foregroundStyle(countColor)
                    .widgetAccentable()
                if entry.isOver {
                    Text("Calories over")
                        .font(.system(size: max(number * 0.2, 13), weight: .semibold))
                        .foregroundStyle(countColor)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            CalorieBar(used: used, fill: countColor, track: track, height: bar)
        }
    }

    private func ring(_ macro: WidgetMacro, lineWidth: CGFloat) -> some View {
        MacroRing(used: macro.used, color: isFullColor ? macro.color : .white, track: track, lineWidth: lineWidth)
    }

    private func grams(_ macro: WidgetMacro, size: CGFloat, unit: CGFloat) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(abs(macro.gramsLeft).formatted()).font(.system(size: size, weight: .bold))
            Text(macro.gramsLeft >= 0 ? "g left" : "g over")
                .font(.system(size: unit, weight: .medium))
                .foregroundStyle(dim)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }
}

// MARK: - Macros

struct WidgetMacro: Identifiable {
    let name: String
    let color: Color
    let eaten: Double
    let goal: Double
    var id: String { name }
    var used: Double { goal > 0 ? eaten / goal : 0 }
    var gramsLeft: Int { Int(goal.rounded()) - Int(eaten.rounded()) }
}

extension CalorieEntry {
    var macros: [WidgetMacro] {
        // Totals saved by early versions have no macro goals.
        let kcal = Double(max(snapshot.goal, 1))
        return [
            WidgetMacro(name: "Protein", color: Clean.protein, eaten: snapshot.protein, goal: snapshot.proteinGoal ?? kcal * 0.25 / 4),
            WidgetMacro(name: "Carbs", color: Clean.carbs, eaten: snapshot.carbs, goal: snapshot.carbsGoal ?? kcal * 0.45 / 4),
            WidgetMacro(name: "Fat", color: Clean.fat, eaten: snapshot.fat, goal: snapshot.fatGoal ?? kcal * 0.30 / 9),
        ]
    }
}
