import Foundation
import NaturalLanguage
@preconcurrency import Translation

// MARK: - Online Live Translation Models

public enum OnlineTranslationEngine: String, Codable, CaseIterable, Identifiable, Sendable, Hashable {
    case appleNative
    case googleTranslate
    case customOpenAI

    public var id: String { rawValue }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .appleNative:
            return L10n.t("Apple 原生翻译", "Apple Native Translation", lang)
        case .googleTranslate:
            return L10n.t("Google 在线翻译", "Google Translate (Online)", lang)
        case .customOpenAI:
            return L10n.t("自定义 OpenAI 接口", "Custom OpenAI-Compatible API", lang)
        }
    }

    public func localizedShortBadge(_ lang: AppLanguage) -> String {
        switch self {
        case .appleNative:
            return L10n.t("Apple 原生", "Apple Native", lang)
        case .googleTranslate:
            return L10n.t("Google 在线", "Google", lang)
        case .customOpenAI:
            return L10n.t("自定义接口", "Custom API", lang)
        }
    }

    public func localizedSubtitle(_ lang: AppLanguage) -> String {
        switch self {
        case .appleNative:
            return L10n.t("复用 macOS 系统语言包 · 零模型内置", "Uses macOS system language packs · No bundled models", lang)
        case .googleTranslate:
            return L10n.t("0 MB 本地占用 · 开箱即用", "0 MB local footprint · Zero config", lang)
        case .customOpenAI:
            return L10n.t("Ollama / LM Studio / DeepSeek / OpenAI", "Ollama / LM Studio / DeepSeek / OpenAI", lang)
        }
    }

    public var systemImage: String {
        switch self {
        case .appleNative: return "apple.logo"
        case .googleTranslate: return "globe"
        case .customOpenAI: return "sparkles"
        }
    }
}

public enum TranslationLanguageCode: String, Codable, CaseIterable, Identifiable, Sendable, Hashable {
    case auto
    case japanese
    case english
    case korean
    case zhHans
    case zhHant

    public var id: String { rawValue }

    public static let sourceCases: [TranslationLanguageCode] = [.auto, .japanese, .english, .korean, .zhHans, .zhHant]
    public static let targetCases: [TranslationLanguageCode] = [.zhHans, .zhHant, .english, .japanese, .korean]

    public var localeLanguage: Locale.Language? {
        switch self {
        case .auto: return nil
        case .japanese: return Locale.Language(identifier: "ja")
        case .english: return Locale.Language(identifier: "en")
        case .korean: return Locale.Language(identifier: "ko")
        case .zhHans: return Locale.Language(identifier: "zh-Hans")
        case .zhHant: return Locale.Language(identifier: "zh-Hant")
        }
    }

    public var googleCode: String {
        switch self {
        case .auto: return "auto"
        case .japanese: return "ja"
        case .english: return "en"
        case .korean: return "ko"
        case .zhHans: return "zh-CN"
        case .zhHant: return "zh-TW"
        }
    }

    public var englishPromptName: String {
        switch self {
        case .auto: return "Auto"
        case .japanese: return "Japanese"
        case .english: return "English"
        case .korean: return "Korean"
        case .zhHans: return "Simplified Chinese"
        case .zhHant: return "Traditional Chinese"
        }
    }

    public func localizedName(_ lang: AppLanguage) -> String {
        switch self {
        case .auto: return L10n.t("自动检测", "Auto Detect", lang)
        case .japanese: return L10n.t("日语", "Japanese", lang)
        case .english: return L10n.t("英语", "English", lang)
        case .korean: return L10n.t("韩语", "Korean", lang)
        case .zhHans: return L10n.t("简体中文", "Simplified Chinese", lang)
        case .zhHant: return L10n.t("繁体中文", "Traditional Chinese", lang)
        }
    }

    public func shortLabel(_ lang: AppLanguage) -> String {
        switch self {
        case .auto: return L10n.t("自动", "Auto", lang)
        case .japanese: return L10n.t("日", "JA", lang)
        case .english: return L10n.t("英", "EN", lang)
        case .korean: return L10n.t("韩", "KO", lang)
        case .zhHans: return L10n.t("简中", "简", lang)
        case .zhHant: return L10n.t("繁中", "繁", lang)
        }
    }

    public var sampleSentence: String {
        switch self {
        case .auto, .japanese:
            return "ようこそ、冒険者さん！ここはプレイフォリオのテスト村です。"
        case .english:
            return "Welcome, adventurer! This is the Playfolio test village."
        case .korean:
            return "모험가님 환영합니다! 여기는 플레이폴리오 테스트 마을입니다."
        case .zhHans:
            return "欢迎来到 Playfolio 测试村庄，冒险者！"
        case .zhHant:
            return "歡迎來到 Playfolio 測試村莊，冒險者！"
        }
    }
}

public enum AppleTranslationAvailability: Sendable, Equatable {
    case installed
    case needsSystemPack
    case unsupported
}

public struct OnlineTranslationResult: Sendable, Equatable {
    public let text: String
    public let engineUsed: OnlineTranslationEngine
    public let elapsedMs: Int
    public let usedGoogleFallback: Bool
    public let needsApplePack: Bool

    public init(
        text: String,
        engineUsed: OnlineTranslationEngine,
        elapsedMs: Int,
        usedGoogleFallback: Bool = false,
        needsApplePack: Bool = false
    ) {
        self.text = text
        self.engineUsed = engineUsed
        self.elapsedMs = elapsedMs
        self.usedGoogleFallback = usedGoogleFallback
        self.needsApplePack = needsApplePack
    }
}

public struct TranslationSettings: Codable, Sendable, Hashable {
    public var endpointURL: String
    public var apiKey: String
    public var modelName: String
    public var targetLanguage: String
    public var enableLiveFallback: Bool
    public var engine: OnlineTranslationEngine
    public var sourceLanguage: TranslationLanguageCode
    public var targetLanguageCode: TranslationLanguageCode
    public var autoFallbackToGoogleIfAppleUnavailable: Bool
    public var enableLiveOCRTranslation: Bool
    public var googleAPIKey: String
    public var settingsSchemaVersion: Int

    public init(
        endpointURL: String = "http://127.0.0.1:11434/v1/chat/completions",
        apiKey: String = "",
        modelName: String = "qwen2.5:7b",
        targetLanguage: String = "Simplified Chinese",
        enableLiveFallback: Bool = false,
        engine: OnlineTranslationEngine = .appleNative,
        sourceLanguage: TranslationLanguageCode = .auto,
        targetLanguageCode: TranslationLanguageCode = .zhHans,
        autoFallbackToGoogleIfAppleUnavailable: Bool = false,
        enableLiveOCRTranslation: Bool = true,
        googleAPIKey: String = "",
        settingsSchemaVersion: Int = 2
    ) {
        self.endpointURL = endpointURL
        self.apiKey = apiKey
        self.modelName = modelName
        self.targetLanguage = targetLanguage
        self.enableLiveFallback = enableLiveFallback
        self.engine = engine
        self.sourceLanguage = sourceLanguage
        self.targetLanguageCode = targetLanguageCode
        self.autoFallbackToGoogleIfAppleUnavailable = autoFallbackToGoogleIfAppleUnavailable
        self.enableLiveOCRTranslation = enableLiveOCRTranslation
        self.googleAPIKey = googleAPIKey
        self.settingsSchemaVersion = settingsSchemaVersion
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.endpointURL = try c.decodeIfPresent(String.self, forKey: .endpointURL) ?? "http://127.0.0.1:11434/v1/chat/completions"
        self.apiKey = try c.decodeIfPresent(String.self, forKey: .apiKey) ?? ""
        self.modelName = try c.decodeIfPresent(String.self, forKey: .modelName) ?? "qwen2.5:7b"
        self.targetLanguage = try c.decodeIfPresent(String.self, forKey: .targetLanguage) ?? "Simplified Chinese"
        self.enableLiveFallback = try c.decodeIfPresent(Bool.self, forKey: .enableLiveFallback) ?? false
        self.engine = try c.decodeIfPresent(OnlineTranslationEngine.self, forKey: .engine) ?? .appleNative
        self.sourceLanguage = try c.decodeIfPresent(TranslationLanguageCode.self, forKey: .sourceLanguage) ?? .auto
        self.targetLanguageCode = try c.decodeIfPresent(TranslationLanguageCode.self, forKey: .targetLanguageCode) ?? .zhHans
        let schema = try c.decodeIfPresent(Int.self, forKey: .settingsSchemaVersion) ?? 1
        if schema < 2 {
            // Migrate away from legacy silent Google fallback default (build 30) so Apple Native stays pure.
            self.autoFallbackToGoogleIfAppleUnavailable = false
            self.settingsSchemaVersion = 2
        } else {
            self.autoFallbackToGoogleIfAppleUnavailable = try c.decodeIfPresent(Bool.self, forKey: .autoFallbackToGoogleIfAppleUnavailable) ?? false
            self.settingsSchemaVersion = schema
        }
        self.enableLiveOCRTranslation = try c.decodeIfPresent(Bool.self, forKey: .enableLiveOCRTranslation) ?? true
        self.googleAPIKey = try c.decodeIfPresent(String.self, forKey: .googleAPIKey) ?? ""
    }
}

public protocol TranslationProvider: Sendable {
    func translate(_ text: String, context: String?) async throws -> String
}

public enum TranslationError: LocalizedError, Sendable {
    case invalidEndpoint(String)
    case httpError(Int, String)
    case rateLimited(provider: String)
    case malformedResponse
    case appleLanguagePackNotInstalled(source: String, target: String)
    case unsupportedLanguagePair(source: String, target: String)
    case networkUnavailable(String)

    public var errorDescription: String? {
        localizedMessage(.en)
    }

    public func localizedMessage(_ lang: AppLanguage) -> String {
        switch self {
        case .invalidEndpoint(let url):
            return L10n.t("无效的翻译接口地址：\(url)", "Invalid translation endpoint URL: \(url)", lang)
        case .httpError(let code, let body):
            let clean = Self.sanitizeErrorBody(body)
            return L10n.t(
                "翻译接口请求失败 (HTTP \(code))\(clean.isEmpty ? "" : "：\(clean)")",
                "Translation API error (HTTP \(code))\(clean.isEmpty ? "" : ": \(clean)")",
                lang
            )
        case .rateLimited(let provider):
            return L10n.t(
                "\(provider) 当前网络触发限流 (HTTP 429)。建议启用「Apple 原生翻译」系统离线语言包、填写个人 Google Cloud API Key，或稍后再试。",
                "\(provider) rate-limited this network (HTTP 429). Try enabling the offline Apple Native language pack, adding a personal Google Cloud API Key, or retrying later.",
                lang
            )
        case .malformedResponse:
            return L10n.t("翻译接口返回的数据格式异常。", "Unexpected response format from translation endpoint.", lang)
        case .appleLanguagePackNotInstalled(let source, let target):
            return L10n.t(
                "Apple 系统翻译语言包未启用 (\(source) → \(target))，请先下载系统语言包。",
                "Apple Translation language pack is not installed (\(source) → \(target)).",
                lang
            )
        case .unsupportedLanguagePair(let source, let target):
            return L10n.t(
                "当前不支持该翻译语种对 (\(source) → \(target))。",
                "Unsupported translation language pair (\(source) → \(target)).",
                lang
            )
        case .networkUnavailable(let detail):
            return L10n.t("翻译网络请求失败：\(detail)", "Translation network unavailable: \(detail)", lang)
        }
    }

    public static func looksLikeHTML(_ text: String) -> Bool {
        let head = text.prefix(256).lowercased()
        return head.contains("<html") || head.contains("<!doctype") || head.contains("<head") || head.contains("<body")
    }

    public static func sanitizeErrorBody(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        if looksLikeHTML(trimmed) {
            return ""
        }
        if trimmed.count <= 180 {
            return trimmed
        }
        return String(trimmed.prefix(180)) + "..."
    }
}

// MARK: - Google Online Translator (Zero-Config GTX + Optional Official Cloud v2 Key)

public actor GoogleWebTranslator {
    private let session: URLSession
    private var apiKey: String
    private var cache: [String: String] = [:]
    private var cacheOrder: [String] = []
    private var rateLimitedUntil: Date?
    private let maxCacheEntries = 512

    public init(apiKey: String = "", session: URLSession? = nil) {
        self.apiKey = apiKey
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.ephemeral
            config.httpShouldSetCookies = false
            config.httpCookieAcceptPolicy = .never
            config.requestCachePolicy = .reloadIgnoringLocalCacheData
            self.session = URLSession(configuration: config)
        }
    }

    public func updateAPIKey(_ newKey: String) {
        let trimmed = newKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed != apiKey {
            apiKey = trimmed
            rateLimitedUntil = nil
        }
    }

    public func translate(
        _ text: String,
        source: TranslationLanguageCode = .auto,
        target: TranslationLanguageCode = .zhHans,
        bypassCooldown: Bool = false
    ) async throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }

        let key = "\(source.googleCode)|\(target.googleCode)|\(trimmed)"
        if let hit = cache[key] {
            return hit
        }

        if !bypassCooldown, let until = rateLimitedUntil, Date() < until {
            throw TranslationError.rateLimited(provider: "Google Translate")
        }

        let trimmedAPIKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let result: String
        if !trimmedAPIKey.isEmpty {
            result = try await translateOfficialV2(trimmed, source: source, target: target, apiKey: trimmedAPIKey)
        } else {
            result = try await translateGTX(trimmed, source: source, target: target)
        }

        rateLimitedUntil = nil
        insertCache(key: key, value: result)
        return result
    }

    public static func makeGTXRequest(
        text: String,
        source: TranslationLanguageCode,
        target: TranslationLanguageCode
    ) throws -> URLRequest {
        let usePOST = text.utf8.count > 180 || text.contains("\n")
        var components = URLComponents(string: "https://translate.googleapis.com/translate_a/single")!
        if usePOST {
            components.queryItems = [
                URLQueryItem(name: "client", value: "gtx"),
                URLQueryItem(name: "sl", value: source.googleCode),
                URLQueryItem(name: "tl", value: target.googleCode),
                URLQueryItem(name: "dt", value: "t")
            ]
            guard let url = components.url else {
                throw TranslationError.invalidEndpoint("https://translate.googleapis.com/translate_a/single")
            }
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.timeoutInterval = 12
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
            var bodyAllowed = CharacterSet.urlQueryAllowed
            bodyAllowed.remove(charactersIn: "&+=?")
            let encoded = text.addingPercentEncoding(withAllowedCharacters: bodyAllowed) ?? text
            request.httpBody = Data("q=\(encoded)".utf8)
            return request
        } else {
            components.queryItems = [
                URLQueryItem(name: "client", value: "gtx"),
                URLQueryItem(name: "sl", value: source.googleCode),
                URLQueryItem(name: "tl", value: target.googleCode),
                URLQueryItem(name: "dt", value: "t"),
                URLQueryItem(name: "q", value: text)
            ]
            guard let url = components.url else {
                throw TranslationError.invalidEndpoint("https://translate.googleapis.com/translate_a/single")
            }
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.timeoutInterval = 12
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            return request
        }
    }

    private func translateGTX(
        _ text: String,
        source: TranslationLanguageCode,
        target: TranslationLanguageCode
    ) async throws -> String {
        let request = try Self.makeGTXRequest(text: text, source: source, target: target)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw TranslationError.networkUnavailable(error.localizedDescription)
        }

        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            let body = String(decoding: data, as: UTF8.self)
            if http.statusCode == 429 || TranslationError.looksLikeHTML(body) {
                rateLimitedUntil = Date().addingTimeInterval(30)
                throw TranslationError.rateLimited(provider: "Google Translate")
            }
            throw TranslationError.httpError(http.statusCode, body)
        }
        let bodyPreview = String(decoding: data.prefix(256), as: UTF8.self)
        if TranslationError.looksLikeHTML(bodyPreview) {
            rateLimitedUntil = Date().addingTimeInterval(30)
            throw TranslationError.rateLimited(provider: "Google Translate")
        }
        return try Self.parseGTXResponse(data)
    }

    private func translateOfficialV2(
        _ text: String,
        source: TranslationLanguageCode,
        target: TranslationLanguageCode,
        apiKey: String
    ) async throws -> String {
        var components = URLComponents(string: "https://translation.googleapis.com/language/translate/v2")!
        components.queryItems = [URLQueryItem(name: "key", value: apiKey)]
        guard let url = components.url else {
            throw TranslationError.invalidEndpoint("https://translation.googleapis.com/language/translate/v2")
        }

        var payload: [String: Any] = [
            "q": text,
            "target": target.googleCode,
            "format": "text"
        ]
        if source != .auto {
            payload["source"] = source.googleCode
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw TranslationError.networkUnavailable(error.localizedDescription)
        }

        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            let body = String(decoding: data, as: UTF8.self)
            if http.statusCode == 429 || TranslationError.looksLikeHTML(body) {
                throw TranslationError.rateLimited(provider: "Google Cloud Translation")
            }
            throw TranslationError.httpError(http.statusCode, body)
        }
        return try Self.parseOfficialV2Response(data)
    }

    private func insertCache(key: String, value: String) {
        if cache[key] == nil {
            cacheOrder.append(key)
        }
        cache[key] = value
        if cacheOrder.count > maxCacheEntries {
            let overflow = cacheOrder.count - maxCacheEntries
            for oldKey in cacheOrder.prefix(overflow) {
                cache.removeValue(forKey: oldKey)
            }
            cacheOrder.removeFirst(overflow)
        }
    }

    public static func parseGTXResponse(_ data: Data) throws -> String {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [Any],
              let segments = root.first as? [Any] else {
            throw TranslationError.malformedResponse
        }
        var output = ""
        output.reserveCapacity(segments.count * 16)
        for seg in segments {
            if let pair = seg as? [Any], let chunk = pair.first as? String {
                output.append(chunk)
            }
        }
        guard !output.isEmpty else {
            throw TranslationError.malformedResponse
        }
        return output
    }

    public static func parseOfficialV2Response(_ data: Data) throws -> String {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let dataNode = root["data"] as? [String: Any],
              let translations = dataNode["translations"] as? [[String: Any]],
              let first = translations.first,
              let translated = first["translatedText"] as? String else {
            throw TranslationError.malformedResponse
        }
        return decodeBasicHTMLEntities(translated)
    }

    static func decodeBasicHTMLEntities(_ text: String) -> String {
        guard text.contains("&") else { return text }
        var s = text
        s = s.replacingOccurrences(of: "&quot;", with: "\"")
        s = s.replacingOccurrences(of: "&#39;", with: "'")
        s = s.replacingOccurrences(of: "&apos;", with: "'")
        s = s.replacingOccurrences(of: "&lt;", with: "<")
        s = s.replacingOccurrences(of: "&gt;", with: ">")
        s = s.replacingOccurrences(of: "&amp;", with: "&")
        return s
    }
}

// MARK: - Apple Native Translator (System Translation.framework, Zero Bundled Models)

public actor AppleNativeTranslator {
    private var sessions: [String: TranslationSession] = [:]
    private var cache: [String: String] = [:]
    private var cacheOrder: [String] = []
    private let maxCacheEntries = 512

    public init() {}

    public static func detectSourceLanguage(for text: String) -> TranslationLanguageCode {
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        guard let dominant = recognizer.dominantLanguage else { return .japanese }
        switch dominant {
        case .japanese: return .japanese
        case .english: return .english
        case .korean: return .korean
        case .simplifiedChinese: return .zhHans
        case .traditionalChinese: return .zhHant
        default: return .japanese
        }
    }

    /// Returns true when the text is predominantly already written in the target language (>= 4 meaningful chars, > 80%).
    public static func isPredominantlyTargetLanguage(_ text: String, target: TranslationLanguageCode) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }

        var hanCount = 0
        var kanaCount = 0
        var hangulCount = 0
        var latinCount = 0

        for scalar in trimmed.unicodeScalars {
            let v = scalar.value
            if (0x3040...0x309F).contains(v) || (0x30A0...0x30FF).contains(v) || (0xFF66...0xFF9F).contains(v) {
                kanaCount += 1
            } else if (0xAC00...0xD7AF).contains(v) || (0x1100...0x11FF).contains(v) || (0x3130...0x318F).contains(v) {
                hangulCount += 1
            } else if (0x4E00...0x9FFF).contains(v) || (0x3400...0x4DBF).contains(v) {
                hanCount += 1
            } else if (0x41...0x5A).contains(v) || (0x61...0x7A).contains(v) {
                latinCount += 1
            }
        }

        let total = hanCount + kanaCount + hangulCount + latinCount
        guard total >= 4 else { return false }

        let recognizer = NLLanguageRecognizer()
        recognizer.processString(trimmed)
        let dominant = recognizer.dominantLanguage

        switch target {
        case .zhHans:
            if kanaCount > 0 || hangulCount > 0 { return false }
            let hanRatio = Double(hanCount) / Double(total)
            return hanRatio > 0.80 && (dominant == nil || dominant == .simplifiedChinese)
        case .zhHant:
            if kanaCount > 0 || hangulCount > 0 { return false }
            let hanRatio = Double(hanCount) / Double(total)
            return hanRatio > 0.80 && dominant == .traditionalChinese
        case .japanese:
            let jpRatio = Double(hanCount + kanaCount) / Double(total)
            return kanaCount > 0 && jpRatio > 0.80
        case .korean:
            let koRatio = Double(hangulCount) / Double(total)
            return koRatio > 0.80
        case .english:
            let enRatio = Double(latinCount) / Double(total)
            return enRatio > 0.80 && (dominant == nil || dominant == .english)
        case .auto:
            return false
        }
    }

    public static func availability(
        source: TranslationLanguageCode,
        target: TranslationLanguageCode
    ) async -> AppleTranslationAvailability {
        let resolvedSource = (source == .auto) ? .japanese : source
        guard let srcLocale = resolvedSource.localeLanguage,
              let dstLocale = target.localeLanguage else {
            return .unsupported
        }
        let status = await LanguageAvailability().status(from: srcLocale, to: dstLocale)
        switch status {
        case .installed: return .installed
        case .supported: return .needsSystemPack
        case .unsupported: return .unsupported
        @unknown default: return .unsupported
        }
    }

    public func invalidateSessions() {
        sessions.removeAll()
    }

    public func translate(
        _ text: String,
        source: TranslationLanguageCode,
        target: TranslationLanguageCode
    ) async throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }

        let resolvedSource = (source == .auto) ? Self.detectSourceLanguage(for: trimmed) : source
        if resolvedSource == target {
            return trimmed
        }

        let cacheKey = "\(resolvedSource.rawValue)|\(target.rawValue)|\(trimmed)"
        if let hit = cache[cacheKey] {
            return hit
        }

        guard let srcLocale = resolvedSource.localeLanguage,
              let dstLocale = target.localeLanguage else {
            throw TranslationError.unsupportedLanguagePair(source: resolvedSource.rawValue, target: target.rawValue)
        }

        let status = await LanguageAvailability().status(from: srcLocale, to: dstLocale)
        switch status {
        case .supported:
            throw TranslationError.appleLanguagePackNotInstalled(source: resolvedSource.rawValue, target: target.rawValue)
        case .unsupported:
            throw TranslationError.unsupportedLanguagePair(source: resolvedSource.rawValue, target: target.rawValue)
        case .installed:
            break
        @unknown default:
            throw TranslationError.unsupportedLanguagePair(source: resolvedSource.rawValue, target: target.rawValue)
        }

        let sessionKey = "\(resolvedSource.rawValue)->\(target.rawValue)"
        let session: TranslationSession
        if let existing = sessions[sessionKey] {
            session = existing
        } else {
            if #available(macOS 26.4, *) {
                session = TranslationSession(installedSource: srcLocale, target: dstLocale, preferredStrategy: .lowLatency)
            } else {
                session = TranslationSession(installedSource: srcLocale, target: dstLocale)
            }
            sessions[sessionKey] = session
        }

        let response = try await session.translate(trimmed)
        let output = response.targetText.trimmingCharacters(in: .whitespacesAndNewlines)
        insertCache(key: cacheKey, value: output)
        return output
    }

    private func insertCache(key: String, value: String) {
        if cache[key] == nil {
            cacheOrder.append(key)
        }
        cache[key] = value
        if cacheOrder.count > maxCacheEntries {
            let overflow = cacheOrder.count - maxCacheEntries
            for oldKey in cacheOrder.prefix(overflow) {
                cache.removeValue(forKey: oldKey)
            }
            cacheOrder.removeFirst(overflow)
        }
    }
}

// MARK: - OpenAI-Compatible Custom API Translator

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
        if newSettings.targetLanguage != settings.targetLanguage ||
            newSettings.targetLanguageCode != settings.targetLanguageCode ||
            newSettings.modelName != settings.modelName {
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

        let targetName = settings.targetLanguage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? settings.targetLanguageCode.englishPromptName
            : settings.targetLanguage
        let systemPrompt = """
        You are an accurate game localization translator. Translate the user's game dialogue or UI text naturally into \(targetName). Preserve character tone, formatting tags, and placeholders. Output ONLY the translated text with no commentary.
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
            let body = String(decoding: data, as: UTF8.self)
            if http.statusCode == 429 {
                throw TranslationError.rateLimited(provider: "OpenAI API")
            }
            throw TranslationError.httpError(http.statusCode, body)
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

// MARK: - Unified Online Translator Orchestrator

public actor UnifiedOnlineTranslator {
    private var settings: TranslationSettings
    private let appleTranslator: AppleNativeTranslator
    private let googleTranslator: GoogleWebTranslator
    private let openAITranslator: OpenAICompatibleTranslator

    public init(settings: TranslationSettings, session: URLSession? = nil) {
        self.settings = settings
        self.appleTranslator = AppleNativeTranslator()
        self.googleTranslator = GoogleWebTranslator(apiKey: settings.googleAPIKey, session: session)
        self.openAITranslator = OpenAICompatibleTranslator(settings: settings, session: session ?? .shared)
    }

    public func updateSettings(_ newSettings: TranslationSettings) async {
        self.settings = newSettings
        await googleTranslator.updateAPIKey(newSettings.googleAPIKey)
        await openAITranslator.updateSettings(newSettings)
    }

    public func invalidateAppleSessions() async {
        await appleTranslator.invalidateSessions()
    }

    public func translate(
        _ text: String,
        sourceOverride: TranslationLanguageCode? = nil,
        context: String? = nil,
        bypassCooldown: Bool = false
    ) async throws -> OnlineTranslationResult {
        let start = CFAbsoluteTimeGetCurrent()
        let src = sourceOverride ?? settings.sourceLanguage
        let dst = settings.targetLanguageCode

        func elapsed() -> Int {
            max(1, Int(((CFAbsoluteTimeGetCurrent() - start) * 1000).rounded()))
        }

        switch settings.engine {
        case .appleNative:
            do {
                let translated = try await appleTranslator.translate(text, source: src, target: dst)
                return OnlineTranslationResult(text: translated, engineUsed: .appleNative, elapsedMs: elapsed())
            } catch HakuCore.TranslationError.appleLanguagePackNotInstalled {
                guard settings.autoFallbackToGoogleIfAppleUnavailable else {
                    throw TranslationError.appleLanguagePackNotInstalled(source: src.rawValue, target: dst.rawValue)
                }
                let fallback = try await googleTranslator.translate(text, source: src, target: dst, bypassCooldown: bypassCooldown)
                return OnlineTranslationResult(
                    text: fallback,
                    engineUsed: .googleTranslate,
                    elapsedMs: elapsed(),
                    usedGoogleFallback: true,
                    needsApplePack: true
                )
            }

        case .googleTranslate:
            let translated = try await googleTranslator.translate(text, source: src, target: dst, bypassCooldown: bypassCooldown)
            return OnlineTranslationResult(text: translated, engineUsed: .googleTranslate, elapsedMs: elapsed())

        case .customOpenAI:
            let translated = try await openAITranslator.translate(text, context: context)
            return OnlineTranslationResult(text: translated, engineUsed: .customOpenAI, elapsedMs: elapsed())
        }
    }
}
