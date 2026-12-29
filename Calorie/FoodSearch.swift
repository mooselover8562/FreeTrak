//
//  FoodSearch.swift
//  Calorie
//
//  Food lookup by name: everyday foods from a list built into the app, brands from Open Food Facts.
//

import Foundation

/// A food found by searching, with nutrition per 100 g and the portions it's usually eaten in.
nonisolated struct FoodItem: Identifiable, Hashable, Sendable {
    struct Portion: Hashable, Sendable {
        let name: String
        let grams: Double
    }

    let id: String
    let name: String
    var brand: String?
    let kcalPer100g: Double
    let proteinPer100g: Double
    let carbsPer100g: Double
    let fatPer100g: Double
    /// Nil when the source doesn't say. Sodium is in milligrams.
    var fiberPer100g: Double?
    var sugarPer100g: Double?
    var sodiumPer100g: Double?
    /// Most usual portion first. Can be empty.
    let portions: [Portion]

    func calories(grams: Double) -> Int { Int((kcalPer100g * grams / 100).rounded()) }

    var fullName: String {
        guard let brand, !name.localizedCaseInsensitiveContains(brand) else { return name }
        return "\(brand) \(name)"
    }
}

extension FoodItem {
    func draft(grams: Double) -> DraftEntry {
        let factor = grams / 100
        return DraftEntry(name: fullName,
                          calories: calories(grams: grams),
                          protein: proteinPer100g * factor,
                          carbs: carbsPer100g * factor,
                          fat: fatPer100g * factor,
                          fiber: fiberPer100g.map { $0 * factor },
                          sugar: sugarPer100g.map { $0 * factor },
                          sodium: sodiumPer100g.map { $0 * factor },
                          source: .search)
    }
}

// MARK: - Everyday foods

/// About 5,000 everyday foods from USDA FoodData Central, stored in the app so searches stay on the device.
/// `Tools/make-foods.py` builds the file.
nonisolated struct BasicFoods: Sendable {
    private struct Record: Decodable {
        struct Serving: Decodable {
            let n: String
            let g: Double
        }
        let n: String
        /// kcal, protein, carbs, fat, fiber and sugar in grams, then sodium in milligrams, per 100 g.
        let v: [Double]
        let s: [Serving]
        let a: [String]?
    }

    private struct Indexed: Sendable {
        let item: FoodItem
        let words: [String]
        let aliases: [[String]]
        /// The part before the first comma, such as "egg" in "Egg, whole, raw".
        let head: [String]
    }

    private let foods: [Indexed]

    /// Loaded on first use, off the main thread.
    static let shared = Task.detached(priority: .userInitiated) { try BasicFoods() }

    init() throws {
        guard let url = Bundle.main.url(forResource: "BasicFoods", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let records = try JSONDecoder().decode([Record].self, from: Data(contentsOf: url))
        foods = records.compactMap { record in
            guard record.v.count == 7 else { return nil }
            let item = FoodItem(id: "basic-" + record.n, name: record.n,
                                kcalPer100g: record.v[0], proteinPer100g: record.v[1],
                                carbsPer100g: record.v[2], fatPer100g: record.v[3],
                                fiberPer100g: record.v[4], sugarPer100g: record.v[5],
                                sodiumPer100g: record.v[6],
                                portions: record.s.map { FoodItem.Portion(name: $0.n, grams: $0.g) })
            return Indexed(item: item,
                           words: Self.words(record.n),
                           aliases: (record.a ?? []).flatMap { $0.components(separatedBy: ",") }.map(Self.words),
                           head: Self.words(record.n.components(separatedBy: ",")[0]))
        }
    }

    /// Foods where every word of the query starts a word in the name or an alternate name, best match first.
    func search(_ query: String, limit: Int = 50) -> [FoodItem] {
        let terms = Self.words(query)
        guard !terms.isEmpty else { return [] }

        var matches: [(score: Double, order: Int)] = []
        for (order, food) in foods.enumerated() {
            if let score = Self.score(food, terms: terms) { matches.append((score, order)) }
        }
        return matches
            .sorted { ($0.score, $0.order) < ($1.score, $1.order) }
            .prefix(limit)
            .map { foods[$0.order].item }
    }

    /// Words that describe the ordinary form of a food, so they don't push it down the list.
    private static let plainWords: Set<String> = ["raw", "whole", "cooked", "plain"]

    /// Lower is better; nil means no match.
    private static func score(_ food: Indexed, terms: [String]) -> Double? {
        let length = Double(food.words.count { !plainWords.contains($0) }) * 0.2
        if food.head == terms { return length - 2 }
        // The query is another name for this food, such as "Coke" for cola.
        if food.aliases.contains(terms) { return length }
        var score = length
        for term in terms {
            var best: Double?
            for (index, word) in food.words.enumerated() where word.hasPrefix(term) {
                let cost = Double(min(index, 4)) + (word == term ? 0 : 1.5)
                best = min(best ?? cost, cost)
            }
            if best == nil, food.aliases.contains(where: { $0.contains { $0.hasPrefix(term) } }) {
                best = food.aliases.contains { $0.contains(term) } ? 4 : 6
            }
            guard let best else { return nil }
            score += best
        }
        return score
    }

    /// Lowercase words without accents, with simple plurals removed so "eggs" finds "egg".
    static func words(_ text: String) -> [String] {
        text.replacingOccurrences(of: "['’]", with: "", options: .regularExpression)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .map(singular)
    }

    private static func singular(_ word: String) -> String {
        guard word.count > 3 else { return word }
        if word.hasSuffix("oes") { return String(word.dropLast(2)) }
        if word.hasSuffix("s"), !word.hasSuffix("ss") { return String(word.dropLast()) }
        return word
    }
}
