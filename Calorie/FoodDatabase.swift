//
//  FoodDatabase.swift
//  Calorie
//

import Foundation

struct ScannedProduct {
    let barcode: String
    let name: String
    let servingSizeText: String?
    let servingGrams: Double?
    let kcalPer100g: Double
    let proteinPer100g: Double
    let carbsPer100g: Double
    let fatPer100g: Double

    func draft(grams: Double) -> DraftEntry {
        let factor = grams / 100
        return DraftEntry(name: name,
                          calories: Int((kcalPer100g * factor).rounded()),
                          protein: proteinPer100g * factor,
                          carbs: carbsPer100g * factor,
                          fat: fatPer100g * factor,
                          source: .barcode)
    }
}

/// Barcode lookups against Open Food Facts (free, no API key).
enum FoodDatabase {
    static func lookup(barcode: String) async throws -> ScannedProduct? {
        var components = URLComponents(string: "https://world.openfoodfacts.org/api/v2/product/\(barcode).json")!
        components.queryItems = [URLQueryItem(name: "fields",
                                              value: "product_name,brands,serving_size,serving_quantity,nutriments")]
        var request = URLRequest(url: components.url!)
        request.setValue("FreeTrak-iOS/1.0 (personal use)", forHTTPHeaderField: "User-Agent")

        let (data, _) = try await URLSession.shared.data(for: request)
        let response = try JSONDecoder().decode(OFFResponse.self, from: data)
        guard response.status == 1, let product = response.product else { return nil }

        let n = product.nutriments
        // Some products only list energy in kJ.
        guard let kcal = n.kcal ?? n.kj.map({ $0 / 4.184 }) else { return nil }

        let brand = product.brands?.components(separatedBy: ",").first?.trimmingCharacters(in: .whitespaces)
        let name = [brand, product.productName?.trimmingCharacters(in: .whitespaces)]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " ")

        return ScannedProduct(barcode: barcode,
                              name: name.isEmpty ? "Scanned item" : name,
                              servingSizeText: product.servingSize,
                              servingGrams: product.servingQuantity.flatMap { $0 > 0 ? $0 : nil },
                              kcalPer100g: kcal,
                              proteinPer100g: n.protein ?? 0,
                              carbsPer100g: n.carbs ?? 0,
                              fatPer100g: n.fat ?? 0)
    }
}

// MARK: - Open Food Facts response
// OFF data is user-contributed, so numbers sometimes arrive as strings; decode leniently.

nonisolated private struct OFFResponse: Decodable {
    let status: Int
    let product: OFFProduct?
}

nonisolated private struct OFFProduct: Decodable {
    let productName: String?
    let brands: String?
    let servingSize: String?
    let servingQuantity: Double?
    let nutriments: OFFNutriments

    enum CodingKeys: String, CodingKey {
        case productName = "product_name", brands, servingSize = "serving_size"
        case servingQuantity = "serving_quantity", nutriments
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        productName = try? c.decode(String.self, forKey: .productName)
        brands = try? c.decode(String.self, forKey: .brands)
        servingSize = try? c.decode(String.self, forKey: .servingSize)
        servingQuantity = c.lenientDouble(.servingQuantity)
        nutriments = (try? c.decode(OFFNutriments.self, forKey: .nutriments)) ?? OFFNutriments()
    }
}

nonisolated private struct OFFNutriments: Decodable {
    var kcal: Double?
    var kj: Double?
    var protein: Double?
    var carbs: Double?
    var fat: Double?

    enum CodingKeys: String, CodingKey {
        case kcal = "energy-kcal_100g", kj = "energy_100g"
        case protein = "proteins_100g", carbs = "carbohydrates_100g", fat = "fat_100g"
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kcal = c.lenientDouble(.kcal)
        kj = c.lenientDouble(.kj)
        protein = c.lenientDouble(.protein)
        carbs = c.lenientDouble(.carbs)
        fat = c.lenientDouble(.fat)
    }
}

nonisolated private extension KeyedDecodingContainer {
    func lenientDouble(_ key: Key) -> Double? {
        if let value = try? decode(Double.self, forKey: key) { return value }
        if let string = try? decode(String.self, forKey: key) { return Double(string) }
        return nil
    }
}
