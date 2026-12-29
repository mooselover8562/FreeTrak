//
//  RetroWidgetView.swift
//  CalorieWidget
//
//  The home screen widgets: the same panels and dots as the app's front screen.
//

import WidgetKit
import SwiftUI

struct RetroWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    let entry: CalorieEntry

    /// Tinted and clear home screens drop the colors, so panels turn to faint glass with white on top.
    private var isFullColor: Bool { renderingMode == .fullColor }
    private var ink: Color { isFullColor ? Retro.ink : .white }
    private var dim: Color { isFullColor ? Retro.dim : .white.opacity(0.7) }
    private var unlit: Color { isFullColor ? Retro.soft : .white.opacity(0.25) }
    private var used: Double { entry.snapshot.goal > 0 ? Double(entry.snapshot.calories) / Double(entry.snapshot.goal) : 0 }

    var body: some View {
        Group {
            switch family {
            case .systemMedium: medium
            case .systemLarge: large
            default: calories(number: 50, columns: 10, rows: 4, padding: 13)
            }
        }
        .padding(8)
        .foregroundStyle(ink)
        // The layout is a fixed picture, so its lettering keeps one size.
        .dynamicTypeSize(.large)
        .containerBackground(Retro.body, for: .widget)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(entry.accessibilitySummary)
    }

    // MARK: Sizes

    private var medium: some View {
        HStack(spacing: 7) {
            calories(number: 56, columns: 15, rows: 4, padding: 14)
            VStack(spacing: 7) {
                ForEach(entry.macros) { macro in
                    VStack(spacing: 5) {
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text(macro.name).font(Retro.display(12))
                            Spacer(minLength: 2)
                            grams(macro, size: 15)
                        }
                        gauge(macro)
                    }
                    .padding(.horizontal, 10)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background { panel(12) }
                }
            }
            .frame(width: 124)
        }
    }

    private var large: some View {
        VStack(spacing: 8) {
            calories(number: 104, columns: 20, rows: 5, padding: 18)
            HStack(spacing: 8) {
                ForEach(entry.macros) { macro in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(macro.name).font(Retro.display(13))
                        grams(macro, size: 25)
                        gauge(macro).padding(.top, 5)
                    }
                    .padding(.horizontal, 11)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .background { panel(16) }
                }
            }
            .frame(height: 100)
        }
    }

    // MARK: Pieces

    /// Just the number while there are calories left, centered above the dots. Over the goal, a line says so.
    private func calories(number: CGFloat, columns: Int, rows: Int, padding: CGFloat) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                Text(abs(entry.remaining).formatted())
                    .font(Retro.display(entry.isOver ? number * 0.82 : number))
                    .tracking(-number * 0.025)
                    .foregroundStyle(!isFullColor ? .white : entry.isOver ? Retro.alert : Retro.number)
                    .widgetAccentable()
                if entry.isOver {
                    Text("Calories over")
                        .font(Retro.display(max(number * 0.2, 12)))
                        .foregroundStyle(isFullColor ? Retro.alert : .white)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            DotGauge(used: used, columns: columns, rows: rows, lit: ink, unlit: unlit, marker: isFullColor ? Retro.red : .white)
        }
        .padding(padding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { panel(16) }
    }

    private func grams(_ macro: WidgetMacro, size: CGFloat) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(abs(macro.gramsLeft).formatted()).font(Retro.display(size))
            Text(macro.gramsLeft >= 0 ? "g left" : "g over")
                .font(Retro.display(size > 20 ? 12 : 10))
                .foregroundStyle(dim)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    private func gauge(_ macro: WidgetMacro) -> some View {
        DotGauge.macro(used: macro.used, lit: ink, unlit: unlit)
    }

    private func panel(_ radius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(isFullColor ? Retro.panel : .white.opacity(0.12))
    }
}

// MARK: - Macros

struct WidgetMacro: Identifiable {
    let name: String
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
            WidgetMacro(name: "Protein", eaten: snapshot.protein, goal: snapshot.proteinGoal ?? kcal * 0.25 / 4),
            WidgetMacro(name: "Carbs", eaten: snapshot.carbs, goal: snapshot.carbsGoal ?? kcal * 0.45 / 4),
            WidgetMacro(name: "Fat", eaten: snapshot.fat, goal: snapshot.fatGoal ?? kcal * 0.30 / 9),
        ]
    }
}
