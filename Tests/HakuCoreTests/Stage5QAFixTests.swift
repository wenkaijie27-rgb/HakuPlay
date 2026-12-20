import Foundation
import Testing
@testable import HakuCore

@Suite("v0.9.1 Gemini QA Fixes (Failure Summaries & Legacy Demo Export Title)")
struct Stage5QAFixTests {

    @Test("RuntimeUpdateChecker.localizedFailureSummary maps common HTTP and network errors cleanly")
    func testLocalizedFailureSummaries() {
        #expect(RuntimeUpdateChecker.localizedFailureSummary(for: "Download failed: HTTP 403 from github.com", lang: .zhHans) == "源站限流 (HTTP 403)")
        #expect(RuntimeUpdateChecker.localizedFailureSummary(for: "Download failed: HTTP 403 from github.com", lang: .en) == "Rate limited (HTTP 403)")

        #expect(RuntimeUpdateChecker.localizedFailureSummary(for: "HTTP 429 Too Many Requests", lang: .zhHans) == "源站限流 (HTTP 429)")
        #expect(RuntimeUpdateChecker.localizedFailureSummary(for: "HTTP 429 Too Many Requests", lang: .en) == "Rate limited (HTTP 429)")

        #expect(RuntimeUpdateChecker.localizedFailureSummary(for: "Download failed: HTTP 404 from github.com", lang: .zhHans) == "发布页未找到 (HTTP 404)")
        #expect(RuntimeUpdateChecker.localizedFailureSummary(for: "Download failed: HTTP 404 from github.com", lang: .en) == "Not found (HTTP 404)")

        #expect(RuntimeUpdateChecker.localizedFailureSummary(for: "Download failed: HTTP 502 from nightly.link", lang: .zhHans) == "源站异常 (HTTP 502)")
        #expect(RuntimeUpdateChecker.localizedFailureSummary(for: "Download failed: HTTP 502 from nightly.link", lang: .en) == "Upstream error (HTTP 502)")

        #expect(RuntimeUpdateChecker.localizedFailureSummary(for: "The request timed out.", lang: .zhHans) == "请求超时")
        #expect(RuntimeUpdateChecker.localizedFailureSummary(for: "The request timed out.", lang: .en) == "Request timed out")

        #expect(RuntimeUpdateChecker.localizedFailureSummary(for: "The Internet connection appears to be offline.", lang: .zhHans) == "网络连接失败")
        #expect(RuntimeUpdateChecker.localizedFailureSummary(for: "The Internet connection appears to be offline.", lang: .en) == "Network error")

        #expect(RuntimeUpdateChecker.localizedFailureSummary(for: "Could not find a compatible macOS release asset for mkxp-z.", lang: .zhHans) == "暂无匹配 macOS 构建")
        #expect(RuntimeUpdateChecker.localizedFailureSummary(for: "Could not find a compatible macOS release asset for mkxp-z.", lang: .en) == "No macOS build found")

        let longRaw = String(repeating: "x", count: 60)
        #expect(RuntimeUpdateChecker.localizedFailureSummary(for: longRaw, lang: .en) == String(repeating: "x", count: 36) + "…")
    }

    @Test("SaveArchiveCodec writes rebranded displayTitle into manifest for legacy bundled Demo")
    func testExportArchiveUsesDisplayTitleForLegacyDemo() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("PlayfolioQAFix-\(UUID().uuidString)", isDirectory: true)
        let gameDir = root.appendingPathComponent("HakuPlay-Demo-RPG", isDirectory: true)
        let saveDir = root.appendingPathComponent("saves", isDirectory: true)
        let archiveURL = root.appendingPathComponent("demo.playfolio-save.zip")
        try fm.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: saveDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }

        try "slot-data".write(to: saveDir.appendingPathComponent("file1.rpgsave"), atomically: true, encoding: .utf8)

        let legacyDemo = GameEntry(
            title: "星屑の冒険者 (HakuPlay Demo)",
            rootPath: gameDir.path,
            engine: .rpgMakerMV,
            preferredBackend: .wkWebView
        )
        let codec = SaveArchiveCodec()
        let manifest = try codec.exportArchive(
            from: saveDir,
            game: legacyDemo,
            appVersion: "0.9.1",
            includeSnapshots: false,
            to: archiveURL
        )
        #expect(manifest.gameTitle == "星屑の冒険者 (Playfolio Demo)")

        let inspection = try codec.inspectArchive(at: archiveURL, targetGame: legacyDemo)
        #expect(inspection.manifest.gameTitle == "星屑の冒険者 (Playfolio Demo)")
    }
}
