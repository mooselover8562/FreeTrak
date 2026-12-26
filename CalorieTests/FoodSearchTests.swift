//
//  FoodSearchTests.swift
//  CalorieTests
//

import Foundation
import Testing
@testable import Calorie

struct FoodSearchTests {
    @Test(arguments: [
        ("banana", "Banana, raw"),
        ("Bananas", "Banana, raw"),
        ("apple", "Apple, raw"),
        ("egg", "Egg, whole"),
        ("rice", "Rice, "),
        ("oatmeal", "Oatmeal"),
        ("tomatoes", "Tomatoes, "),
        ("cookies", "Cookie"),
        ("chicken breast", "Chicken breast"),
        ("big mac", "Big Mac"),
        ("spaghetti", "Pasta, cooked"),
        ("pepsi", "Soft drink, "),
    ])
    func topResult(query: String, prefix: String) throws {
        let results = try BasicFoods().search(query)
        #expect(results.first?.name.hasPrefix(prefix) == true, "\(results.prefix(6).map(\.name))")
    }

    @Test func noMatchesForNonsenseOrPunctuation() throws {
        let foods = try BasicFoods()
        #expect(foods.search("zzqqx").isEmpty)
        #expect(foods.search(" (\"").isEmpty)
    }

    @Test func bananaPortion() throws {
        let banana = try #require(try BasicFoods().search("banana").first)
        #expect(banana.portions.first == .init(name: "1 banana", grams: 126))
        #expect(banana.draft(grams: 126).calories == 122)
    }

    @Test func brandResultsAreCleaned() {
        let json = """
        {"hits":[
          {"code":"1","brands":["xx:cheerios"],"product_name":"Cheerios","nutriments":{"energy-kcal_100g":359}},
          {"code":"2","brands":["xx:cheerios"],"product_name":"Cheerios","serving_quantity":39.0,"nutriments":{"energy-kcal_100g":358.97}},
          {"code":"3","brands":null,"product_name":"No nutrition","nutriments":{}},
          {"code":"4","product_name":"Impossible","nutriments":{"energy-kcal_100g":4000}},
          {"code":"5","brands":["xx:Clif"],"product_name":"Bar","nutriments":{"energy-kj_100g":1600}}
        ]}
        """
        let foods = FoodDatabase.foodItems(fromSearch: Data(json.utf8))
        #expect(foods.map(\.id) == ["off-2", "off-5"])
        #expect(foods.map(\.fullName) == ["Cheerios", "Clif Bar"])
        #expect(foods.last?.calories(grams: 100) == 382)
    }
}
