import Foundation
import CoreGraphics
import Testing
@testable import HakuCore
@testable import HakuOCR

private final class MockGoogleURLProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var requestCount = 0
    nonisolated(unsafe) static var statusCode = 200
    nonisolated(unsafe) static var responseJSON = #"[[["你好，","こんにちは、",null,null,1],["冒险者！","冒険者！",null,null,1]],null,"ja"]"#

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.requestCount += 1
        let data = Data(Self.responseJSON.utf8)
        let response = HTTPURLResponse(
            url: request.url!,
            statusCode: Self.statusCode,
            httpVersion: nil,
            headerFields: ["Content-Type": Self.statusCode == 200 ? "application/json" : "text/html"]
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
        #expect(decoded.sourceLanguage == .auto)
        #expect(decoded.targetLanguageCode == .zhHans)
        #expect(decoded.autoFallbackToGoogleIfAppleUnavailable == false)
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

    @Test("Google 429 HTML response converts to clean rateLimited error with zero HTML tags")
    func google429Sanitized() async {
        MockGoogleURLProtocol.requestCount = 0
        MockGoogleURLProtocol.statusCode = 429
        MockGoogleURLProtocol.responseJSON = "<!DOCTYPE html><html><head><title>Sorry</title></head><body>automated queries</body></html>"
        defer {
            MockGoogleURLProtocol.statusCode = 200
            MockGoogleURLProtocol.responseJSON = #"[[["你好，","こんにちは、",null,null,1],["冒险者！","冒険者！",null,null,1]],null,"ja"]"#
        }

        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockGoogleURLProtocol.self]
        let session = URLSession(configuration: config)
        let translator = GoogleWebTranslator(apiKey: "", session: session)

        do {
            _ = try await translator.translate("テスト", source: .japanese, target: .zhHans)
            Issue.record("Expected rateLimited error")
        } catch let err as HakuCore.TranslationError {
            if case .rateLimited = err {
                let zh = err.localizedMessage(.zhHans)
                let en = err.localizedMessage(.en)
                #expect(!zh.contains("<html") && !zh.contains("<body") && zh.contains("429"))
                #expect(!en.contains("<html") && !en.contains("<body") && en.contains("429"))
            } else {
                Issue.record("Expected .rateLimited, got \(err)")
            }
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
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

    @Test("TranslationLanguageCode provides synced sample sentences matching each language")
    func sampleSentencesMatchLanguages() {
        #expect(AppleNativeTranslator.detectSourceLanguage(for: TranslationLanguageCode.japanese.sampleSentence) == .japanese)
        #expect(AppleNativeTranslator.detectSourceLanguage(for: TranslationLanguageCode.english.sampleSentence) == .english)
        #expect(AppleNativeTranslator.detectSourceLanguage(for: TranslationLanguageCode.korean.sampleSentence) == .korean)
        #expect(AppleNativeTranslator.detectSourceLanguage(for: TranslationLanguageCode.zhHans.sampleSentence) == .zhHans)
        #expect(!TranslationLanguageCode.zhHant.sampleSentence.isEmpty)
        #expect(!TranslationLanguageCode.auto.sampleSentence.isEmpty)
    }

    @Test("CaptureRegionPreset scales proportionally across resized window resolutions")
    func captureRegionProportionalScaling() {
        let norm = CaptureRegionPreset.dialogueBottom.normalizedRect
        let r1 = CaptureRegionPreset.cropPixelRect(imageWidth: 1000, imageHeight: 800, normalizedRect: norm)
        let r2 = CaptureRegionPreset.cropPixelRect(imageWidth: 2000, imageHeight: 1600, normalizedRect: norm)
        #expect(r1.minX == 30 && r1.minY == 496 && r1.width == 940 && r1.height == 288)
        #expect(r2.minX == r1.minX * 2)
        #expect(r2.minY == r1.minY * 2)
        #expect(r2.width == r1.width * 2)
        #expect(r2.height == r1.height * 2)

        // Clamps out-of-bounds normalized input safely
        let clamped = CaptureRegionPreset.cropPixelRect(
            imageWidth: 500,
            imageHeight: 400,
            normalizedRect: CGRect(x: 0.9, y: 0.9, width: 0.5, height: 0.5)
        )
        #expect(clamped.maxX <= 500 && clamped.maxY <= 400 && clamped.width >= 1 && clamped.height >= 1)
    }

    @Test("OCRLanguagePreset defaults to multi-language auto mode")
    func ocrPresetAutoDefault() {
        #expect(OCRLanguagePreset.allCases.first == .auto)
        #expect(OCRLanguagePreset.auto.translationSourceLanguage == .auto)
        #expect(OCRLanguagePreset.auto.recognitionLanguages.contains("ja-JP"))
        #expect(OCRLanguagePreset.auto.recognitionLanguages.contains("zh-Hans"))
        #expect(OCRLanguagePreset.auto.recognitionLanguages.contains("en-US"))
        #expect(OCRLanguagePreset.auto.recognitionLanguages.contains("ko-KR"))
    }

    @Test("AppUpdateManager atomic swap script falls back to ditto across volumes")
    func updaterScriptDittoFallback() {
        let script = AppUpdateManager.makeAtomicSwapAndRelaunchScript(
            oldPID: 12345,
            stagedAppPath: "/tmp/stage/Playfolio.app",
            targetAppPath: "/Applications/Playfolio.app",
            stagingDirPath: "/tmp/stage",
            needsAdmin: false
        )
        #expect(script.contains("mv '/tmp/stage/Playfolio.app' '/Applications/Playfolio.app' || /usr/bin/ditto '/tmp/stage/Playfolio.app' '/Applications/Playfolio.app'"))
    }
}
