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

    @Test("WindowCaptureRegion supports full window, proportional custom scaling, and AppKit drag conversion")
    func captureRegionProportionalScaling() {
        let full = WindowCaptureRegion.cropPixelRect(imageWidth: 1280, imageHeight: 720, region: .fullWindow)
        #expect(full == CGRect(x: 0, y: 0, width: 1280, height: 720))

        let norm = CGRect(x: 0.1, y: 0.7, width: 0.8, height: 0.25)
        let r1 = WindowCaptureRegion.cropPixelRect(imageWidth: 1000, imageHeight: 800, region: .custom(norm))
        let r2 = WindowCaptureRegion.cropPixelRect(imageWidth: 2000, imageHeight: 1600, region: .custom(norm))
        #expect(r1.minX == 100 && r1.minY == 560 && r1.width == 800 && r1.height == 200)
        #expect(r2.minX == r1.minX * 2)
        #expect(r2.minY == r1.minY * 2)
        #expect(r2.width == r1.width * 2)
        #expect(r2.height == r1.height * 2)

        // AppKit bottom-left drag rect converts cleanly to top-left normalized coordinates
        let converted = WindowCaptureRegion.normalizedRect(
            fromAppKitDragRect: CGRect(x: 100, y: 40, width: 800, height: 200),
            insideWindowSize: CGSize(width: 1000, height: 800)
        )
        #expect(converted != nil)
        #expect(abs((converted?.minX ?? 0) - 0.1) < 0.001)
        #expect(abs((converted?.minY ?? 0) - 0.7) < 0.001)
        #expect(abs((converted?.width ?? 0) - 0.8) < 0.001)
        #expect(abs((converted?.height ?? 0) - 0.25) < 0.001)

        // Tiny accidental clicks are rejected
        #expect(WindowCaptureRegion.normalizedRect(
            fromAppKitDragRect: CGRect(x: 10, y: 10, width: 12, height: 8),
            insideWindowSize: CGSize(width: 1000, height: 800)
        ) == nil)
    }

    @Test("TranslationSettings migrates legacy v1 silent Google fallback to false while preserving v2")
    func settingsV2Migration() throws {
        let legacyV1 = #"{"engine":"appleNative","sourceLanguage":"english","targetLanguageCode":"zhHans","autoFallbackToGoogleIfAppleUnavailable":true}"#
        let migrated = try JSONDecoder().decode(TranslationSettings.self, from: Data(legacyV1.utf8))
        #expect(migrated.settingsSchemaVersion == 2)
        #expect(migrated.autoFallbackToGoogleIfAppleUnavailable == false)

        let explicitV2 = #"{"settingsSchemaVersion":2,"engine":"appleNative","sourceLanguage":"japanese","targetLanguageCode":"zhHans","autoFallbackToGoogleIfAppleUnavailable":true}"#
        let kept = try JSONDecoder().decode(TranslationSettings.self, from: Data(explicitV2.utf8))
        #expect(kept.settingsSchemaVersion == 2)
        #expect(kept.autoFallbackToGoogleIfAppleUnavailable == true)
    }

    @Test("AppleNativeTranslator skips text already predominantly in target language")
    func targetLanguageSkipHeuristic() {
        #expect(AppleNativeTranslator.isPredominantlyTargetLanguage("这是一段简体中文测试文本，无需再发翻译请求。", target: .zhHans) == true)
        #expect(AppleNativeTranslator.isPredominantlyTargetLanguage("ようこそ、冒険者さん！ここはテスト村です。", target: .zhHans) == false)
        #expect(AppleNativeTranslator.isPredominantlyTargetLanguage("Welcome, adventurer! This is a test village.", target: .zhHans) == false)
        #expect(AppleNativeTranslator.isPredominantlyTargetLanguage("Welcome, adventurer! This is a test village.", target: .english) == true)
    }

    @Test("GoogleWebTranslator uses GET for short single-line queries and POST form body for long/multiline text")
    func googleGTXRequestMethod() throws {
        let shortReq = try GoogleWebTranslator.makeGTXRequest(text: "こんにちは", source: .auto, target: .zhHans)
        #expect(shortReq.httpMethod == "GET")

        let multiReq = try GoogleWebTranslator.makeGTXRequest(text: "line one\nline two", source: .auto, target: .zhHans)
        #expect(multiReq.httpMethod == "POST")
        #expect(multiReq.httpBody != nil)
        let body = String(decoding: multiReq.httpBody!, as: UTF8.self)
        #expect(body.hasPrefix("q="))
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
