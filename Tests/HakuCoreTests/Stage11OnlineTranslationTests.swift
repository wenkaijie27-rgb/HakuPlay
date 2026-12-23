import Foundation
import Testing
@testable import HakuCore

private final class MockGoogleURLProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var requestCount = 0
    nonisolated(unsafe) static var responseJSON = #"[[["你好，","こんにちは、",null,null,1],["冒险者！","冒険者！",null,null,1]],null,"ja"]"#

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.requestCount += 1
        let data = Data(Self.responseJSON.utf8)
        let response = HTTPURLResponse(
            url: request.url!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        )!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

@Suite("Phase 15B Online Real-Time Translation", .serialized)
struct Stage11OnlineTranslationTests {
    @Test("GoogleWebTranslator parses multi-segment GTX JSON and rejects malformed payloads")
    func parseGTX() throws {
        let sample = #"[[["你好，","こんにちは、",null,null,1],["世界！\n","世界！\n",null,null,1]],null,"ja"]"#
        let parsed = try GoogleWebTranslator.parseGTXResponse(Data(sample.utf8))
        #expect(parsed == "你好，世界！\n")

        #expect(throws: TranslationError.self) {
            _ = try GoogleWebTranslator.parseGTXResponse(Data("{}".utf8))
        }
    }

    @Test("GoogleWebTranslator parses official v2 JSON and unescapes HTML entities")
    func parseOfficialV2() throws {
        let sample = #"{"data":{"translations":[{"translatedText":"Don&#39;t &quot;stop&quot; &amp; run!"}]}}"#
        let parsed = try GoogleWebTranslator.parseOfficialV2Response(Data(sample.utf8))
        #expect(parsed == #"Don't "stop" & run!"#)
    }

    @Test("AppleNativeTranslator detects Japanese, English, Korean, and Simplified Chinese")
    func detectLanguage() {
        #expect(AppleNativeTranslator.detectSourceLanguage(for: "ようこそ、冒険者さん！ここはテスト村です。") == .japanese)
        #expect(AppleNativeTranslator.detectSourceLanguage(for: "Welcome, adventurer! This is the test village.") == .english)
        #expect(AppleNativeTranslator.detectSourceLanguage(for: "모험가님 환영합니다! 여기는 테스트 마을입니다.") == .korean)
        #expect(AppleNativeTranslator.detectSourceLanguage(for: "欢迎来到测试村庄，冒险者！") == .zhHans)
    }

    @Test("TranslationSettings decodes legacy payloads and backup redacts googleAPIKey by default")
    func legacyDecodeAndBackupRedaction() throws {
        let legacyJSON = #"{"endpointURL":"http://127.0.0.1:11434/v1/chat/completions","apiKey":"","modelName":"qwen2.5:7b","targetLanguage":"Simplified Chinese","enableLiveFallback":false}"#
        let decoded = try JSONDecoder().decode(TranslationSettings.self, from: Data(legacyJSON.utf8))
        #expect(decoded.engine == .appleNative)
        #expect(decoded.sourceLanguage == .japanese)
        #expect(decoded.targetLanguageCode == .zhHans)
        #expect(decoded.autoFallbackToGoogleIfAppleUnavailable == true)
        #expect(decoded.enableLiveOCRTranslation == true)
        #expect(decoded.googleAPIKey.isEmpty)

        var full = decoded
        full.engine = .googleTranslate
        full.sourceLanguage = .korean
        full.targetLanguageCode = .english
        full.autoFallbackToGoogleIfAppleUnavailable = false
        full.googleAPIKey = "AIzaSecretTestKey"

        let redactedSnap = TranslationBackupSnapshot(from: full, includeAPIKey: false)
        #expect(redactedSnap.googleAPIKey == nil)
        #expect(redactedSnap.engine == .googleTranslate)

        let restored = redactedSnap.applying(to: TranslationSettings())
        #expect(restored.engine == .googleTranslate)
        #expect(restored.sourceLanguage == .korean)
        #expect(restored.targetLanguageCode == .english)
        #expect(restored.autoFallbackToGoogleIfAppleUnavailable == false)
        #expect(restored.googleAPIKey.isEmpty)

        let includedSnap = TranslationBackupSnapshot(from: full, includeAPIKey: true)
        #expect(includedSnap.googleAPIKey == "AIzaSecretTestKey")
    }

    @Test("UnifiedOnlineTranslator caches repeated Google Translate queries")
    func googleCaching() async throws {
        MockGoogleURLProtocol.requestCount = 0
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockGoogleURLProtocol.self]
        let session = URLSession(configuration: config)

        let settings = TranslationSettings(
            engine: .googleTranslate,
            sourceLanguage: .japanese,
            targetLanguageCode: .zhHans
        )
        let orchestrator = UnifiedOnlineTranslator(settings: settings, session: session)
        let first = try await orchestrator.translate("こんにちは、冒険者！")
        let second = try await orchestrator.translate("こんにちは、冒険者！")

        #expect(first.text == "你好，冒险者！")
        #expect(first.engineUsed == .googleTranslate)
        #expect(second.text == "你好，冒险者！")
        #expect(MockGoogleURLProtocol.requestCount == 1)
    }

    @Test("SettingsSearchCatalog matches online translation keywords")
    func searchMatches() {
        let googleHits = SettingsSearchCatalog.search("google", includeAdvanced: false).map(\.id)
        #expect(googleHits.contains(.onlineTranslationEngine))

        let appleHits = SettingsSearchCatalog.search("苹果翻译", includeAdvanced: false).map(\.id)
        #expect(appleHits.contains(.onlineTranslationEngine))

        let liveHits = SettingsSearchCatalog.search("实时翻译", includeAdvanced: false).map(\.id)
        #expect(liveHits.contains(.onlineTranslationEngine))
    }
}
