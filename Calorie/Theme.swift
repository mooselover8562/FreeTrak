//
//  Theme.swift
//  Calorie
//
//  Hex colors and daily nutrition targets.
//

import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

// MARK: - Macro goals

/// Daily macro targets derived from the calorie goal: protein from body weight,
/// the remaining calories split 55% carbs / 45% fat.
struct MacroGoals: Equatable {
    var protein: Double
    var carbs: Double
    var fat: Double

    static func recommended(calories: Int, weightKg: Double) -> MacroGoals {
        let kcal = Double(max(calories, 0))
        let protein = min(max(weightKg * 1.6, 50), kcal * 0.35 / 4)
        let rest = max(kcal - protein * 4, 0)
        return MacroGoals(protein: protein.rounded(), carbs: (rest * 0.55 / 4).rounded(),
                          fat: (rest * 0.45 / 9).rounded())
    }
}

/// Daily targets for everything besides calories and macros. Sources are listed in SourcesView.
enum NutrientTargets {
    /// A goal to reach: 14 g for every 1,000 kcal.
    static func fiber(calories: Int) -> Double { (Double(max(calories, 0)) * 14 / 1000).rounded() }
    /// A limit in grams for total sugar. The lower limits people quote cover added sugar only,
    /// which most food data doesn't list separately.
    static let sugar = 90.0
    /// A limit in milligrams.
    static let sodium = 2300.0
}
