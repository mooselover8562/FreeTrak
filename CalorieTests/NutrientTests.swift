//
//  NutrientTests.swift
//  CalorieTests
//

import Foundation
import Testing
@testable import Calorie

struct NutrientTests {
    @Test func everydayFoodsHaveNutrients() throws {
        let banana = try #require(try BasicFoods().search("banana").first)
        let draft = banana.draft(grams: 126)
        #expect(try #require(draft.fiber) > 1)
        #expect(try #require(draft.sugar) > 10)
        #expect(try #require(draft.sodium) < 10)
    }

    @Test func brandSodiumBecomesMilligramsAndMissingStaysUnknown() throws {
        let json = """
        {"hits":[
          {"code":"1","product_name":"Soup","nutriments":{"energy-kcal_100g":50,"fiber_100g":"1.5","sugars_100g":3,"sodium_100g":0.4}},
          {"code":"2","product_name":"Mystery","nutriments":{"energy-kcal_100g":200,"sodium_100g":400}}
        ]}
        """
        let foods = FoodDatabase.foodItems(fromSearch: Data(json.utf8))
        let soup = try #require(foods.first).draft(grams: 200)
        #expect(soup.fiber == 3 && soup.sugar == 6 && soup.sodium == 800)
        let mystery = try #require(foods.last).draft(grams: 100)
        #expect(mystery.fiber == nil && mystery.sugar == nil && mystery.sodium == nil)
    }

    @Test func estimateWorksWithAndWithoutNewNutrients() throws {
        let full = #"{"name":"Bowl","calories":600,"protein":40,"carbs":60,"fat":20,"fiber":9,"sugar":5,"sodium":1200}"#
        let draft = try JSONDecoder().decode(NutritionEstimate.self, from: Data(full.utf8)).draft(source: .photo)
        #expect(draft.fiber == 9 && draft.sugar == 5 && draft.sodium == 1200)
        let old = #"{"name":"Bowl","calories":600,"protein":40,"carbs":60,"fat":20}"#
        #expect(try JSONDecoder().decode(NutritionEstimate.self, from: Data(old.utf8)).sodium == nil)
    }

    @Test func nutrientsSurviveLoggingAndFavorites() {
        let draft = DraftEntry(name: "Soup", calories: 100, protein: 1, carbs: 2, fat: 3,
                               fiber: 4, sugar: 5, sodium: 600, source: .search)
        let again = SavedFood(FoodEntry(draft).template).template.makeEntry(at: .now)
        #expect(again.fiber == 4 && again.sugar == 5 && again.sodium == 600)
        #expect(DraftEntry(again).sodium == 600)
    }

    @Test func fiberFollowsCalories() {
        #expect(NutrientTargets.fiber(calories: 2000) == 28)
    }
}
