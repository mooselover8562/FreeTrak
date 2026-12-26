//
//  UserProfile.swift
//  Calorie
//

import SwiftUI

enum ProfileKey {
    static let sex = "profile.sex"
    static let age = "profile.age"
    static let heightCm = "profile.heightCm"
    static let weightKg = "profile.weightKg"
    static let activity = "profile.activity"
    static let goal = "profile.goal"
    static let weeklyRateKg = "profile.weeklyRateKg"
    static let usesMetric = "profile.usesMetric"
    static let calorieGoal = "calorieGoal"
    static let hasCompletedOnboarding = "hasCompletedOnboarding"
}

enum Sex: String, CaseIterable, Identifiable {
    case male, female, unspecified

    var id: String { rawValue }

    var label: String {
        switch self {
        case .male: "Male"
        case .female: "Female"
        case .unspecified: "Other"
        }
    }

    /// Mifflin-St Jeor constant. "Other" uses the midpoint of the two.
    var bmrOffset: Double {
        switch self {
        case .male: 5
        case .female: -161
        case .unspecified: -78
        }
    }

    /// Don't recommend targets below common safe minimums.
    var minimumCalories: Int { self == .male ? 1500 : 1200 }
}

enum ActivityLevel: String, CaseIterable, Identifiable {
    case sedentary, light, moderate, active, veryActive

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sedentary: "Sedentary"
        case .light: "Lightly active"
        case .moderate: "Moderately active"
        case .active: "Very active"
        case .veryActive: "Extremely active"
        }
    }

    var detail: String {
        switch self {
        case .sedentary: "Desk job, little or no exercise"
        case .light: "Exercise 1–3 days a week"
        case .moderate: "Exercise 3–5 days a week"
        case .active: "Hard exercise 6–7 days a week"
        case .veryActive: "Physical job plus daily training"
        }
    }

    var multiplier: Double {
        switch self {
        case .sedentary: 1.2
        case .light: 1.375
        case .moderate: 1.55
        case .active: 1.725
        case .veryActive: 1.9
        }
    }
}

enum WeightGoal: String, CaseIterable, Identifiable {
    case lose, maintain, gain

    var id: String { rawValue }

    var title: String {
        switch self {
        case .lose: "Lose"
        case .maintain: "Maintain"
        case .gain: "Gain"
        }
    }

}

/// A weekly pace option, shown in the user's units and stored in kilograms.
struct WeeklyRate: Identifiable {
    let kg: Double
    let label: String
    let note: String
    var id: Double { kg }
}

extension WeightGoal {
    /// Roughly 7,700 kcal per kg of body weight, spread over 7 days.
    static let kcalPerDayPerKgWeekly = 1100.0

    func rates(metric: Bool) -> [WeeklyRate] {
        func make(_ value: Double, _ note: String) -> WeeklyRate {
            if metric {
                return WeeklyRate(kg: value, label: "\(value.formatted(.number.precision(.fractionLength(0...2)))) kg per week", note: note)
            }
            let pounds = value.formatted(.number.precision(.fractionLength(0...1)))
            return WeeklyRate(kg: value / WeightFormat.poundsPerKg,
                              label: "\(pounds) lb per week", note: note)
        }
        switch self {
        case .maintain:
            return []
        case .lose:
            let values = metric ? [0.25, 0.5, 0.75, 1.0] : [0.5, 1, 1.5, 2]
            return zip(values, ["Gentle", "Steady · recommended", "Faster", "Aggressive"]).map(make)
        case .gain:
            let values = metric ? [0.25, 0.5] : [0.5, 1]
            return zip(values, ["Lean · recommended", "Faster"]).map(make)
        }
    }

    func defaultRateKg(metric: Bool) -> Double {
        switch self {
        case .maintain: 0
        case .lose: metric ? 0.5 : 1 / WeightFormat.poundsPerKg
        case .gain: metric ? 0.25 : 0.5 / WeightFormat.poundsPerKg
        }
    }

    func dailyAdjustment(rateKg: Double) -> Int {
        let kcal = Int((rateKg * Self.kcalPerDayPerKgWeekly / 10).rounded()) * 10
        switch self {
        case .lose: return -kcal
        case .maintain: return 0
        case .gain: return kcal
        }
    }
}

/// Daily calorie estimate using the Mifflin-St Jeor equation.
struct CaloriePlan {
    let bmr: Double
    let tdee: Double
    let adjustment: Int
    let target: Int
    /// True when the chosen pace would go below the safe minimum, so the target was raised.
    let isCapped: Bool
    let minimum: Int

    init(sex: Sex, age: Int, heightCm: Double, weightKg: Double,
         activity: ActivityLevel, goal: WeightGoal, weeklyRateKg: Double) {
        bmr = 10 * weightKg + 6.25 * heightCm - 5 * Double(age) + sex.bmrOffset
        tdee = bmr * activity.multiplier
        adjustment = goal.dailyAdjustment(rateKg: weeklyRateKg)
        let raw = Int(((tdee + Double(adjustment)) / 10).rounded()) * 10
        minimum = sex.minimumCalories
        isCapped = raw < minimum
        target = max(minimum, raw)
    }
}

/// The user's body stats, persisted in UserDefaults and observable from any view.
struct StoredProfile: DynamicProperty {
    @AppStorage(ProfileKey.sex) var sexRaw = Sex.male.rawValue
    @AppStorage(ProfileKey.age) var age = 25
    @AppStorage(ProfileKey.heightCm) var heightCm = 170.0
    @AppStorage(ProfileKey.weightKg) var weightKg = 70.0
    @AppStorage(ProfileKey.activity) var activityRaw = ActivityLevel.light.rawValue
    @AppStorage(ProfileKey.goal) var goalRaw = WeightGoal.maintain.rawValue
    @AppStorage(ProfileKey.weeklyRateKg) var weeklyRateKg = 0.5
    @AppStorage(ProfileKey.usesMetric) var usesMetric = Locale.current.measurementSystem == .metric

    var sex: Sex { Sex(rawValue: sexRaw) ?? .male }
    var activity: ActivityLevel { ActivityLevel(rawValue: activityRaw) ?? .light }
    var goal: WeightGoal { WeightGoal(rawValue: goalRaw) ?? .maintain }
    var isValid: Bool { (25...400).contains(weightKg) && (100...250).contains(heightCm) }

    var plan: CaloriePlan {
        CaloriePlan(sex: sex, age: age, heightCm: heightCm, weightKg: weightKg,
                    activity: activity, goal: goal, weeklyRateKg: weeklyRateKg)
    }
}
