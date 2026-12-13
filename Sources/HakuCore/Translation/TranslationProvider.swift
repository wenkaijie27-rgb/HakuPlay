import Foundation

public struct TranslationSettings: Codable, Sendable, Hashable {
    public var endpointURL: String
    public var apiKey: String
    public var modelName: String
    public var targetLanguage: String
    public var enableLiveFallback: Bool

    public init(
        endpointURL: String = "http://127.0.0.1:11434/v1/chat/completions",
        apiKey: String = "",
        modelName: String = "qwen2.5:7b",
        targetLanguage: String = "Simplified Chinese",
        enableLiveFallback: Bool = false
    ) {
        self.endpointURL = endpointURL
        self.apiKey = apiKey
        self.modelName = modelName
        self.targetLanguage = targetLanguage
        self.enableLiveFallback = enableLiveFallback
    }
}

public protocol TranslationProvider: Sendable {
    func translate(_ text: String, context: String?) async throws -> String
}

public enum TranslationError: LocalizedError, Sendable {
    case invalidEndpoint(String)
    case httpError(Int, String)
    case malformedResponse

    public var errorDescription: String? {
        switch self {
        case .invalidEndpoint(let url):
            return "Invalid translation endpoint URL: \(url)"
        case .httpError(let code, let body):
            return "Translation API error (\(code)): \(body)"
        case .malformedResponse:
            return "Unexpected response structure from translation endpoint."
        }
    }
}

/// Calls any OpenAI-compatible `/v1/chat/completions` endpoint (Ollama, LM Studio, DeepSeek, OpenAI, etc.).
public actor OpenAICompatibleTranslator: TranslationProvider {
    private var settings: TranslationSettings
    private var cache: [String: String] = [:]
    private let session: URLSession

    public init(settings: TranslationSettings, session: URLSession = .shared) {
        self.settings = settings
        self.session = session
    }

    public func updateSettings(_ newSettings: TranslationSettings) {
        if newSettings.targetLanguage != settings.targetLanguage || newSettings.modelName != settings.modelName {
            cache.removeAll()
        }
        self.settings = newSettings
    }

    public func translate(_ text: String, context: String? = nil) async throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        if let cached = cache[trimmed] {
            return cached
        }

        guard let url = URL(string: settings.endpointURL.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            throw TranslationError.invalidEndpoint(settings.endpointURL)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 25
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !settings.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            request.setValue("Bearer \(settings.apiKey)", forHTTPHeaderField: "Authorization")
        }

        let systemPrompt = """
        You are an accurate game localization translator. Translate the user's game dialogue or UI text naturally into \(settings.targetLanguage). Preserve character tone, formatting tags, and placeholders. Output ONLY the translated text with no commentary.
        """
        var userPrompt = trimmed
        if let context, !context.isEmpty {
            userPrompt = "Context: \(context)\nText:\n\(trimmed)"
        }

        let payload: [String: Any] = [
            "model": settings.modelName,
            "temperature": 0.2,
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user", "content": userPrompt]
            ]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw TranslationError.httpError(http.statusCode, String(decoding: data, as: UTF8.self))
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let first = choices.first,
              let message = first["message"] as? [String: Any],
              let content = message["content"] as? String else {
            throw TranslationError.malformedResponse
        }

        let result = content.trimmingCharacters(in: .whitespacesAndNewlines)
        cache[trimmed] = result
        return result
    }
}
