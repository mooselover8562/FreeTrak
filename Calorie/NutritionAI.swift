//
//  NutritionAI.swift
//  Calorie
//

import UIKit

// MARK: - Providers

/// The AI services a user can connect with their own API key. Usage is billed to their account.
enum AIProvider: String, CaseIterable, Identifiable {
    case claude, openai, gemini

    static let selectionKey = "aiProvider"

    static var current: AIProvider {
        AIProvider(rawValue: UserDefaults.standard.string(forKey: selectionKey) ?? "") ?? .gemini
    }

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .claude: "Claude"
        case .openai: "OpenAI"
        case .gemini: "Google"
        }
    }

    /// Google first: its free tier is the easiest way to get started.
    static let setupOrder: [AIProvider] = [.gemini, .openai, .claude]

    var defaultModel: String {
        switch self {
        case .claude: "claude-sonnet-5-5"
        case .openai: "gpt-5-mini"
        case .gemini: "gemini-3.5-flash-lite"
        }
    }

    /// Another model to try once when the chosen one stays overloaded.
    var fallbackModel: String? {
        switch self {
        case .claude: "claude-haiku-5-5"
        case .openai: nil
        case .gemini: "gemini-3.8-flash"
        }
    }

    var keyPlaceholder: String {
        switch self {
        case .claude: "sk-ant-…"
        case .openai: "sk-…"
        case .gemini: "AIza…"
        }
    }

    var keyURL: URL {
        switch self {
        case .claude: URL(string: "https://console.anthropic.com/settings/keys")!
        case .openai: URL(string: "https://platform.openai.com/api-keys")!
        case .gemini: URL(string: "https://aistudio.google.com/apikey")!
        }
    }

    var billingURL: URL {
        switch self {
        case .claude: URL(string: "https://console.anthropic.com/settings/billing")!
        case .openai: URL(string: "https://platform.openai.com/settings/organization/billing")!
        case .gemini: URL(string: "https://aistudio.google.com/usage")!
        }
    }

    var keychainAccount: String { "apiKey.\(rawValue)" }
    var modelDefaultsKey: String { "model.\(rawValue)" }

    var apiKey: String? {
        guard let key = Keychain.get(keychainAccount), !key.isEmpty else { return nil }
        return key
    }

    /// One-time switch of existing Google users to the current default model, clearing any model
    /// they had saved before (including one picked automatically during setup).
    static func migrateModelDefaults() {
        let key = "migration.geminiFlashLite"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.removeObject(forKey: AIProvider.gemini.modelDefaultsKey)
        UserDefaults.standard.set(true, forKey: key)
    }

    var model: String {
        let saved = UserDefaults.standard.string(forKey: modelDefaultsKey)?
            .trimmingCharacters(in: .whitespaces) ?? ""
        return saved.isEmpty ? defaultModel : saved
    }
}

// MARK: - Errors

enum NutritionAIError: LocalizedError {
    case notConnected(AIProvider)
    case invalidKey(AIProvider)
    case rateLimited(AIProvider, retryAfter: Int?)
    case outOfCredits(AIProvider)
    case overloaded(AIProvider)
    case badImage
    case noResult
    case api(String)

    /// True when the user has hit a usage or billing limit on their own account.
    var isLimit: Bool {
        switch self {
        case .rateLimited, .outOfCredits: true
        default: false
        }
    }

    var provider: AIProvider? {
        switch self {
        case .notConnected(let p), .invalidKey(let p), .rateLimited(let p, _), .outOfCredits(let p), .overloaded(let p): p
        default: nil
        }
    }

    var errorDescription: String? {
        switch self {
        case .notConnected(let p):
            "Connect your \(p.displayName) API key in Settings to analyze photos."
        case .invalidKey(let p):
            "Your \(p.displayName) API key was rejected. Check it in Settings."
        case .rateLimited(let p, let retryAfter):
            if let retryAfter {
                "You've hit your \(p.displayName) rate limit. Try again in \(retryAfter) seconds."
            } else {
                "You've hit your \(p.displayName) rate limit. Wait a minute and try again."
            }
        case .outOfCredits(let p):
            "You've used up your \(p.displayName) credits or quota. Add credits or raise your limit in your \(p.displayName) billing settings."
        case .overloaded(let p):
            "\(p.displayName)'s servers are busy right now, which is common on free tiers. Wait a moment and try again, or choose a lighter model in Settings."
        case .badImage:
            "Couldn't process that image."
        case .noResult:
            "Couldn't get an estimate. Try again."
        case .api(let message):
            message
        }
    }
}

// MARK: - Estimation

nonisolated struct NutritionEstimate: Decodable {
    let name: String
    let calories: Double
    let protein: Double
    let carbs: Double
    let fat: Double
    // Optional, so an answer without them still counts.
    let fiber: Double?
    let sugar: Double?
    let sodium: Double?

    func draft(source: EntrySource) -> DraftEntry {
        DraftEntry(name: name, calories: Int(calories.rounded()), protein: protein,
                   carbs: carbs, fat: fat, fiber: fiber, sugar: sugar, sodium: sodium, source: source)
    }
}

/// Sends a meal photo to the user's chosen provider and gets back a structured nutrition estimate.
enum NutritionAI {
    private static let prompt = """
    You are a nutrition estimator. Identify every food and drink in this photo. Estimate each \
    portion size using visual cues (plate size, utensils, hands, packaging), and account for \
    likely cooking oils, butter, dressings and sauces. If the photo shows a nutrition label, \
    read the values from it instead. Report the totals for everything shown.
    """

    private static let functionName = "log_meal"
    private static let functionDescription = "Record the estimated total nutrition for the meal."

    private static let textPrompt = """
    You are a nutrition estimator. The user will describe what they ate. Estimate the nutrition \
    for everything they list. Where they don't give a portion size, assume a typical single \
    serving. Include likely cooking oils, butter, dressings and sauces for prepared dishes, and \
    use the brand's published values if they name a specific restaurant item or packaged product. \
    Report the totals for everything described.
    """

    private static let fields: [(name: String, type: String, description: String)] = [
        ("name", "string", "Short meal description, e.g. \"Chicken burrito bowl\""),
        ("calories", "number", "Total kilocalories"),
        ("protein", "number", "Total protein in grams"),
        ("carbs", "number", "Total carbohydrates in grams"),
        ("fat", "number", "Total fat in grams"),
        ("fiber", "number", "Total dietary fiber in grams"),
        ("sugar", "number", "Total sugars in grams, both natural and added"),
        ("sodium", "number", "Total sodium in milligrams, including salt used in cooking")
    ]

    /// JSON Schema for the estimate. Gemini's schema dialect wants uppercase type names.
    private static func schema(uppercaseTypes: Bool = false) -> [String: Any] {
        var properties: [String: Any] = [:]
        for field in fields {
            properties[field.name] = ["type": uppercaseTypes ? field.type.uppercased() : field.type,
                                      "description": field.description]
        }
        return ["type": uppercaseTypes ? "OBJECT" : "object",
                "properties": properties,
                "required": fields.map(\.name)]
    }

    static func estimate(from image: UIImage, hint: String,
                         provider: AIProvider) async throws -> NutritionEstimate {
        guard let apiKey = provider.apiKey else { throw NutritionAIError.notConnected(provider) }
        guard let jpeg = image.resized(maxDimension: 1024).jpegData(compressionQuality: 0.7) else {
            throw NutritionAIError.badImage
        }

        var text = prompt
        let note = hint.trimmingCharacters(in: .whitespacesAndNewlines)
        if !note.isEmpty { text += "\n\nThe user added this note about the meal: \(note)" }

        return try await send(provider: provider, apiKey: apiKey,
                              imageBase64: jpeg.base64EncodedString(), text: text)
    }

    /// Estimates nutrition from a typed description like "2 eggs and toast with butter".
    static func estimate(fromDescription description: String,
                         provider: AIProvider) async throws -> NutritionEstimate {
        guard let apiKey = provider.apiKey else { throw NutritionAIError.notConnected(provider) }
        let meal = description.trimmingCharacters(in: .whitespacesAndNewlines)
        return try await send(provider: provider, apiKey: apiKey, imageBase64: nil,
                              text: textPrompt + "\n\nWhat the user ate: \(meal)")
    }

    /// Sends the request, retrying with backoff while the provider is overloaded, then trying
    /// the provider's lighter fallback model once before giving up.
    private static func send(provider: AIProvider, apiKey: String,
                             imageBase64: String?, text: String) async throws -> NutritionEstimate {
        var models = [provider.model]
        if let fallback = provider.fallbackModel, fallback != provider.model { models.append(fallback) }

        var lastError: Error = NutritionAIError.overloaded(provider)
        for model in models {
            for attempt in 0..<3 {
                if attempt > 0 {
                    // 1s, then 2s, with jitter so retries don't pile up
                    let delay = pow(2, Double(attempt - 1)) + Double.random(in: 0...0.5)
                    try await Task.sleep(for: .seconds(delay))
                }
                do {
                    let request = try makeRequest(provider: provider, model: model, apiKey: apiKey,
                                                  imageBase64: imageBase64, text: text)
                    let (data, response) = try await URLSession.shared.data(for: request)
                    try check(response, data: data, provider: provider, model: model)
                    guard let estimate = try parse(data, provider: provider) else { throw NutritionAIError.noResult }
                    return estimate
                } catch NutritionAIError.overloaded(let p) {
                    lastError = NutritionAIError.overloaded(p)
                } catch where model != models[0] {
                    // The fallback itself failed (e.g. not available on this account): report the original overload.
                    throw lastError
                }
            }
        }
        throw lastError
    }

    /// Confirms the key works with a free model-list request (no tokens spent) and returns the
    /// model IDs the account can use for photo analysis.
    static func verify(provider: AIProvider, apiKey: String) async throws -> [String] {
        var request: URLRequest
        switch provider {
        case .claude:
            request = URLRequest(url: URL(string: "https://api.anthropic.com/v1/models?limit=1000")!)
            request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
            request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        case .openai:
            request = URLRequest(url: URL(string: "https://api.openai.com/v1/models")!)
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        case .gemini:
            request = URLRequest(url: URL(string: "https://generativelanguage.googleapis.com/v1beta/models?pageSize=1000")!)
            request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        }
        request.timeoutInterval = 20
        let (data, response) = try await URLSession.shared.data(for: request)
        try check(response, data: data, provider: provider)

        let ids = (try? JSONDecoder().decode(ModelList.self, from: data))?.ids ?? []
        return photoCapableModels(ids, provider: provider)
    }

    /// Filters a provider's full model list down to general chat models, dropping audio,
    /// image-generation, embedding and similar special-purpose models.
    private static func photoCapableModels(_ ids: [String], provider: AIProvider) -> [String] {
        let prefix: String
        let excluded: [String]
        switch provider {
        case .claude:
            prefix = "claude"
            excluded = []
        case .openai:
            prefix = "gpt"
            excluded = ["audio", "realtime", "tts", "transcribe", "image", "search", "instruct"]
        case .gemini:
            prefix = "gemini"
            excluded = ["tts", "image", "live", "embedding", "transcribe", "banana", "computer-use"]
        }
        return ids
            .filter { id in id.hasPrefix(prefix) && !excluded.contains { id.contains($0) } }
            .sorted { $0.localizedStandardCompare($1) == .orderedDescending }
    }

    // MARK: Requests

    private static func makeRequest(provider: AIProvider, model: String, apiKey: String,
                                    imageBase64: String?, text: String) throws -> URLRequest {
        var request: URLRequest
        let body: [String: Any]

        switch provider {
        case .claude:
            request = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
            request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
            request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
            body = [
                "model": model,
                "max_tokens": 1024,
                "tools": [["name": functionName, "description": functionDescription,
                           "input_schema": schema()]],
                "tool_choice": ["type": "tool", "name": functionName],
                "messages": [[
                    "role": "user",
                    "content": (imageBase64.map { image -> [[String: Any]] in
                        [["type": "image",
                          "source": ["type": "base64", "media_type": "image/jpeg", "data": image]]]
                    } ?? []) + [["type": "text", "text": text]]
                ]]
            ]

        case .openai:
            request = URLRequest(url: URL(string: "https://api.openai.com/v1/chat/completions")!)
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
            body = [
                "model": model,
                "tools": [["type": "function",
                           "function": ["name": functionName, "description": functionDescription,
                                        "parameters": schema()]]],
                "tool_choice": ["type": "function", "function": ["name": functionName]],
                "messages": [[
                    "role": "user",
                    "content": [["type": "text", "text": text]] + (imageBase64.map { image -> [[String: Any]] in
                        [["type": "image_url", "image_url": ["url": "data:image/jpeg;base64,\(image)"]]]
                    } ?? [])
                ]]
            ]

        case .gemini:
            let path = model.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? model
            request = URLRequest(url: URL(string:
                "https://generativelanguage.googleapis.com/v1beta/models/\(path):generateContent")!)
            request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
            body = [
                "contents": [[
                    "parts": (imageBase64.map { image -> [[String: Any]] in
                        [["inline_data": ["mime_type": "image/jpeg", "data": image]]]
                    } ?? []) + [["text": text]]
                ]],
                "generationConfig": [
                    "responseMimeType": "application/json",
                    "responseSchema": schema(uppercaseTypes: true)
                ]
            ]
        }

        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        return request
    }

    // MARK: Responses

    private static func parse(_ data: Data, provider: AIProvider) throws -> NutritionEstimate? {
        let decoder = JSONDecoder()
        switch provider {
        case .claude:
            return try decoder.decode(ClaudeResponse.self, from: data)
                .content.first(where: { $0.type == "tool_use" })?.input

        case .openai:
            guard let arguments = try decoder.decode(OpenAIResponse.self, from: data)
                .choices.first?.message.toolCalls?.first?.function.arguments else { return nil }
            return try decoder.decode(NutritionEstimate.self, from: Data(arguments.utf8))

        case .gemini:
            guard let json = try decoder.decode(GeminiResponse.self, from: data)
                .candidates?.first?.content?.parts?.compactMap(\.text).joined(),
                  !json.isEmpty else { return nil }
            return try decoder.decode(NutritionEstimate.self, from: Data(json.utf8))
        }
    }

    /// Turns each provider's HTTP errors into errors the UI can explain, especially usage limits.
    private static func check(_ response: URLResponse, data: Data, provider: AIProvider,
                              model: String? = nil) throws {
        guard let http = response as? HTTPURLResponse else { throw NutritionAIError.api("No response from \(provider.displayName).") }
        guard !(200..<300).contains(http.statusCode) else { return }

        let detail = (try? JSONDecoder().decode(ProviderErrorBody.self, from: data))?.error
        let message = detail?.message ?? ""
        let lowered = message.lowercased()
        let retryAfter = http.value(forHTTPHeaderField: "retry-after").flatMap { Int($0) }

        switch (provider, http.statusCode) {
        case (_, 401), (.gemini, 403):
            throw NutritionAIError.invalidKey(provider)
        case (.gemini, 400) where detail?.status == "INVALID_ARGUMENT" && lowered.contains("api key"):
            throw NutritionAIError.invalidKey(provider)

        // Out of money / quota
        case (.claude, 400) where lowered.contains("credit balance"),
             (_, 402):
            throw NutritionAIError.outOfCredits(provider)
        case (.openai, 429) where detail?.code == "insufficient_quota":
            throw NutritionAIError.outOfCredits(provider)
        case (.gemini, 429) where lowered.contains("per day") || lowered.contains("perday") || lowered.contains("billing"):
            throw NutritionAIError.outOfCredits(provider)

        // Too many requests in a short window
        case (_, 429):
            throw NutritionAIError.rateLimited(provider, retryAfter: retryAfter)

        case (.claude, 529), (_, 503), (_, 500), (_, 502):
            throw NutritionAIError.overloaded(provider)
        case (_, 404):
            throw NutritionAIError.api("Model \"\(model ?? provider.model)\" isn't available. In Settings, tap Connect, then choose one of your available models.")
        default:
            throw NutritionAIError.api(message.isEmpty ? "\(provider.displayName) request failed (HTTP \(http.statusCode))." : message)
        }
    }
}

// MARK: - Response shapes

nonisolated private struct ClaudeResponse: Decodable {
    struct Block: Decodable {
        let type: String
        let input: NutritionEstimate?
    }
    let content: [Block]
}

nonisolated private struct OpenAIResponse: Decodable {
    struct Choice: Decodable { let message: Message }
    struct Message: Decodable {
        let toolCalls: [ToolCall]?
        enum CodingKeys: String, CodingKey { case toolCalls = "tool_calls" }
    }
    struct ToolCall: Decodable { let function: Function }
    struct Function: Decodable { let arguments: String }
    let choices: [Choice]
}

/// Claude and OpenAI return {"data": [{"id"}]}; Gemini returns {"models": [{"name": "models/…"}]}.
nonisolated private struct ModelList: Decodable {
    struct Item: Decodable {
        let id: String?
        let name: String?
    }
    let data: [Item]?
    let models: [Item]?

    var ids: [String] {
        ((data ?? []) + (models ?? [])).compactMap { item in
            item.id ?? item.name.map { $0.hasPrefix("models/") ? String($0.dropFirst(7)) : $0 }
        }
    }
}

nonisolated private struct GeminiResponse: Decodable {
    struct Candidate: Decodable { let content: Content? }
    struct Content: Decodable { let parts: [Part]? }
    struct Part: Decodable { let text: String? }
    let candidates: [Candidate]?
}

/// All three providers wrap errors as {"error": {"message": ...}}; the other fields vary.
nonisolated private struct ProviderErrorBody: Decodable {
    struct Detail: Decodable {
        let message: String?
        let code: String?
        let status: String?

        enum CodingKeys: String, CodingKey { case message, code, status }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            message = try? c.decode(String.self, forKey: .message)
            code = try? c.decode(String.self, forKey: .code)   // Gemini sends an Int here; ignore it
            status = try? c.decode(String.self, forKey: .status)
        }
    }
    let error: Detail
}

// MARK: - Image helpers

extension UIImage {
    func resized(maxDimension: CGFloat) -> UIImage {
        let scale = min(1, maxDimension / max(size.width, size.height))
        guard scale < 1 else { return self }
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: newSize, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
