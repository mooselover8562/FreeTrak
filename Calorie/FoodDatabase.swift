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
    /// Nil when the source doesn't say. Sodium is in milligrams.
    var fiberPer100g: Double?
    var sugarPer100g: Double?
    var sodiumPer100g: Double?

    func draft(grams: Double) -> DraftEntry {
        let factor = grams / 100
        return DraftEntry(name: name,
                          calories: Int((kcalPer100g * factor).rounded()),
                          protein: proteinPer100g * factor,
                          carbs: carbsPer100g * factor,
                          fat: fatPer100g * factor,
                          fiber: fiberPer100g.map { $0 * factor },
                          sugar: sugarPer100g.map { $0 * factor },
                          sodium: sodiumPer100g.map { $0 * factor },
                          source: .barcode)
    }
}

/// Barcode and brand lookups against Open Food Facts (free, no API key).
enum FoodDatabase {
    private static func request(_ url: URL) -> URLRequest {
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.setValue("FreeTrak-iOS/1.0 (personal use)", forHTTPHeaderField: "User-Agent")
        return request
    }

    /// Packaged foods matching the text. Entries without usable nutrition and repeats are left out.
    static func search(_ text: String) async throws -> [FoodItem] {
        // The service reads punctuation as search operators, so send plain words only.
        let words = text.replacingOccurrences(of: "['’]", with: "", options: .regularExpression)
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .map { $0.lowercased() }
        guard !words.isEmpty else { return [] }

        var components = URLComponents(string: "https://search.openfoodfacts.org/search")!
        components.queryItems = [
            URLQueryItem(name: "q", value: words.joined(separator: " ")),
            URLQueryItem(name: "page_size", value: "60"),
            URLQueryItem(name: "fields", value: "code,product_name,brands,serving_size,serving_quantity,nutriments"),
        ]
        let (data, response) = try await URLSession.shared.data(for: request(components.url!))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return foodItems(fromSearch: data)
    }

    static func foodItems(fromSearch data: Data) -> [FoodItem] {
        guard let hits = try? JSONDecoder().decode(OFFSearchResponse.self, from: data).hits else { return [] }
        var seen = Set<String>()
        // Listings with a serving size are more useful, so they come first and win over repeats.
        return hits.enumerated()
            .compactMap { index, hit in hit.foodItem.map { (index: index, item: $0) } }
            .sorted { ($0.item.portions.isEmpty ? 1 : 0, $0.index) < ($1.item.portions.isEmpty ? 1 : 0, $1.index) }
            .filter { seen.insert($0.item.fullName.lowercased() + "|\(Int(($0.item.kcalPer100g / 10).rounded()))").inserted }
            .map(\.item)
    }

    static func lookup(barcode: String) async throws -> ScannedProduct? {
        var components = URLComponents(string: "https://world.openfoodfacts.org/api/v2/product/\(barcode).json")!
        components.queryItems = [URLQueryItem(name: "fields",
                                              value: "product_name,brands,serving_size,serving_quantity,nutriments")]
        let (data, _) = try await URLSession.shared.data(for: request(components.url!))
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
                              fatPer100g: n.fat ?? 0,
                              fiberPer100g: n.fiberGrams,
                              sugarPer100g: n.sugarGrams,
                              sodiumPer100g: n.sodiumMilligrams)
    }
}

// MARK: - Open Food Facts response
// OFF data is user-contributed, so numbers sometimes arrive as strings; decode leniently.

nonisolated private struct OFFResponse: Decodable {
    let status: Int
    let product: OFFProduct?
}

nonisolated private struct OFFSearchResponse: Decodable {
    let hits: [OFFProduct]
}

nonisolated private struct OFFProduct: Decodable {
    let code: String?
    let productName: String?
    let brands: String?
    let servingSize: String?
    let servingQuantity: Double?
    let nutriments: OFFNutriments

    enum CodingKeys: String, CodingKey {
        case code, productName = "product_name", brands, servingSize = "serving_size"
        case servingQuantity = "serving_quantity", nutriments
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        productName = try? c.decode(String.self, forKey: .productName)
        code = try? c.decode(String.self, forKey: .code)
        // Product pages give "Brand, Other"; search gives ["xx:Brand", "xx:Other"].
        brands = (try? c.decode(String.self, forKey: .brands))
            ?? (try? c.decode([String].self, forKey: .brands))?.first?
                .replacingOccurrences(of: "^[a-z]{2}:", with: "", options: .regularExpression)
        servingSize = try? c.decode(String.self, forKey: .servingSize)
        servingQuantity = c.lenientDouble(.servingQuantity)
        nutriments = (try? c.decode(OFFNutriments.self, forKey: .nutriments)) ?? OFFNutriments()
    }

    /// Nil when the listing has no name or its nutrition can't be right.
    var foodItem: FoodItem? {
        guard let code,
              let name = productName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty,
              let kcal = nutriments.kcal ?? nutriments.kj.map({ $0 / 4.184 }), (0...902).contains(kcal)
        else { return nil }
        let protein = nutriments.protein ?? 0, carbs = nutriments.carbs ?? 0, fat = nutriments.fat ?? 0
        guard [protein, carbs, fat].allSatisfy({ (0...100).contains($0) }) else { return nil }

        let brand = brands?.components(separatedBy: ",").first?.trimmingCharacters(in: .whitespaces)
        var portions: [FoodItem.Portion] = []
        if let grams = servingQuantity, grams > 0 {
            portions = [FoodItem.Portion(name: "1 serving", grams: grams)]
        }
        return FoodItem(id: "off-" + code, name: name,
                        brand: brand.flatMap { $0.isEmpty ? nil : $0 == $0.lowercased() ? $0.capitalized : $0 },
                        kcalPer100g: kcal, proteinPer100g: protein, carbsPer100g: carbs, fatPer100g: fat,
                        fiberPer100g: nutriments.fiberGrams, sugarPer100g: nutriments.sugarGrams,
                        sodiumPer100g: nutriments.sodiumMilligrams, portions: portions)
    }
}

nonisolated private struct OFFNutriments: Decodable {
    var kcal: Double?
    var kj: Double?
    var protein: Double?
    var carbs: Double?
    var fat: Double?
    var fiber: Double?
    var sugar: Double?
    /// In grams, unlike on food labels.
    var sodium: Double?

    enum CodingKeys: String, CodingKey {
        case kcal = "energy-kcal_100g", kj = "energy_100g", searchKj = "energy-kj_100g"
        case protein = "proteins_100g", carbs = "carbohydrates_100g", fat = "fat_100g"
        case fiber = "fiber_100g", sugar = "sugars_100g", sodium = "sodium_100g"
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kcal = c.lenientDouble(.kcal)
        kj = c.lenientDouble(.kj) ?? c.lenientDouble(.searchKj)
        protein = c.lenientDouble(.protein)
        carbs = c.lenientDouble(.carbs)
        fat = c.lenientDouble(.fat)
        fiber = c.lenientDouble(.fiber)
        sugar = c.lenientDouble(.sugar)
        sodium = c.lenientDouble(.sodium)
    }

    // Values that can't be right are treated as missing.
    var fiberGrams: Double? { Self.possible(fiber) }
    var sugarGrams: Double? { Self.possible(sugar) }
    /// Pure salt is about 39% sodium.
    var sodiumMilligrams: Double? { Self.possible(sodium, upTo: 40).map { $0 * 1000 } }

    private static func possible(_ grams: Double?, upTo limit: Double = 100) -> Double? {
        grams.flatMap { (0...limit).contains($0) ? $0 : nil }
    }
}

nonisolated private extension KeyedDecodingContainer {
    func lenientDouble(_ key: Key) -> Double? {
        if let value = try? decode(Double.self, forKey: key) { return value }
        if let string = try? decode(String.self, forKey: key) { return Double(string) }
        return nil
    }
}
