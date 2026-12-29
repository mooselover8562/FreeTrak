//
//  Models.swift
//  Calorie
//

import Foundation
import SwiftData

enum EntrySource: String, Codable {
    case photo, barcode, quick, text, search

    var symbol: String {
        switch self {
        case .photo: "camera.fill"
        case .barcode: "barcode"
        case .quick: "bolt.fill"
        case .text: "text.bubble.fill"
        case .search: "fork.knife"
        }
    }
}

@Model
final class FoodEntry {
    var name: String
    var calories: Int
    var protein: Double
    var carbs: Double
    var fat: Double
    /// Nil when unknown, such as for quick adds. Sodium is in milligrams.
    var fiber: Double?
    var sugar: Double?
    var sodium: Double?
    var sourceRaw: String
    var timestamp: Date

    var source: EntrySource { EntrySource(rawValue: sourceRaw) ?? .quick }

    init(name: String, calories: Int, protein: Double = 0, carbs: Double = 0,
         fat: Double = 0, fiber: Double? = nil, sugar: Double? = nil, sodium: Double? = nil,
         source: EntrySource, timestamp: Date = .now) {
        self.name = name
        self.calories = calories
        self.protein = protein
        self.carbs = carbs
        self.fat = fat
        self.fiber = fiber
        self.sugar = sugar
        self.sodium = sodium
        self.sourceRaw = source.rawValue
        self.timestamp = timestamp
    }

    convenience init(_ draft: DraftEntry, timestamp: Date = .now) {
        self.init(name: draft.name, calories: draft.calories, protein: draft.protein,
                  carbs: draft.carbs, fat: draft.fat, fiber: draft.fiber, sugar: draft.sugar,
                  sodium: draft.sodium, source: draft.source, timestamp: timestamp)
    }

    var template: FoodTemplate {
        FoodTemplate(name: name, calories: calories, protein: protein, carbs: carbs, fat: fat,
                     fiber: fiber, sugar: sugar, sodium: sodium, source: source)
    }
}

/// A food the user starred so it's one tap away in Recents.
@Model
final class SavedFood {
    var name: String
    var calories: Int
    var protein: Double
    var carbs: Double
    var fat: Double
    var fiber: Double?
    var sugar: Double?
    var sodium: Double?
    var sourceRaw: String
    var createdAt: Date

    init(_ template: FoodTemplate) {
        name = template.name
        calories = template.calories
        protein = template.protein
        carbs = template.carbs
        fat = template.fat
        fiber = template.fiber
        sugar = template.sugar
        sodium = template.sodium
        sourceRaw = template.source.rawValue
        createdAt = .now
    }

    var template: FoodTemplate {
        FoodTemplate(name: name, calories: calories, protein: protein, carbs: carbs, fat: fat,
                     fiber: fiber, sugar: sugar, sodium: sodium,
                     source: EntrySource(rawValue: sourceRaw) ?? .quick)
    }
}

/// The loggable part of a food, shared by past entries and favorites.
struct FoodTemplate: Hashable {
    var name: String
    var calories: Int
    var protein: Double
    var carbs: Double
    var fat: Double
    var fiber: Double?
    var sugar: Double?
    var sodium: Double?
    var source: EntrySource

    /// Same name and calories counts as the same food.
    var key: String { name.trimmingCharacters(in: .whitespaces).lowercased() + "|\(calories)" }

    func makeEntry(at timestamp: Date) -> FoodEntry {
        FoodEntry(name: name, calories: calories, protein: protein, carbs: carbs, fat: fat,
                  fiber: fiber, sugar: sugar, sodium: sodium, source: source, timestamp: timestamp)
    }

    var detail: String {
        guard protein + carbs + fat > 0 else { return "\(calories) kcal" }
        func g(_ v: Double) -> String { "\(Int(v.rounded()))g" }
        return "\(calories) kcal · P \(g(protein)) · C \(g(carbs)) · F \(g(fat))"
    }
}

/// An unsaved entry the user can edit before it's logged.
struct DraftEntry {
    var name: String
    var calories: Int
    var protein: Double
    var carbs: Double
    var fat: Double
    var fiber: Double?
    var sugar: Double?
    var sodium: Double?
    var source: EntrySource
}

extension DraftEntry {
    init(_ entry: FoodEntry) {
        self.init(name: entry.name, calories: entry.calories, protein: entry.protein,
                  carbs: entry.carbs, fat: entry.fat, fiber: entry.fiber, sugar: entry.sugar,
                  sodium: entry.sodium, source: entry.source)
    }
}

/// One weigh-in per day, stored in kilograms.
@Model
final class WeightEntry {
    var date: Date
    var kilograms: Double

    init(date: Date, kilograms: Double) {
        self.date = Calendar.current.startOfDay(for: date)
        self.kilograms = kilograms
    }
}

enum WeightFormat {
    static let poundsPerKg = 2.20462

    static func value(_ kilograms: Double, metric: Bool) -> Double {
        metric ? kilograms : kilograms * poundsPerKg
    }

    static func kilograms(from value: Double, metric: Bool) -> Double {
        metric ? value : value / poundsPerKg
    }

    static func unit(metric: Bool) -> String { metric ? "kg" : "lb" }

    static func string(_ kilograms: Double, metric: Bool) -> String {
        value(kilograms, metric: metric).formatted(.number.precision(.fractionLength(1))) + " " + unit(metric: metric)
    }
}
