import CoreGraphics
import Foundation
import Testing
@testable import HakuCore

@Suite("Phase 7 Auto-Update, Persistent Signing, Backup Codec & HD Upscale Planner")
struct Phase7FeaturesTests {
    @Test("SemanticVersion parses tags and orders pre-releases accurately")
    func testSemanticVersionParsingAndOrdering() {
        let v061 = SemanticVersion(parsing: "v0.6.1")!
        let v070 = SemanticVersion(parsing: "0.7.0")!
        let v070Beta = SemanticVersion(parsing: "v0.7.0-beta.1")!
        let v100 = SemanticVersion(parsing: "v1.0.0")!

        #expect(v061 < v070Beta)
        #expect(v070Beta < v070)
        #expect(v070 < v100)
        #expect(SemanticVersion(parsing: "not-a-version") == nil)
    }

    @Test("AppUpdateManager selects edition-specific zip assets and builds atomic swap script")
    func testAppUpdateAssetSelectionAndSwapScript() throws {
        let assets = [
            GitHubReleaseAssetPayload(name: "HakuPlay-0.7.0-arm64-macOS27.dmg", size: 12_000_000, browser_download_url: "https://example.com/arm.dmg"),
            GitHubReleaseAssetPayload(name: "HakuPlay-0.7.0-arm64-macOS27.zip", size: 11_000_000, browser_download_url: "https://example.com/arm.zip"),
            GitHubReleaseAssetPayload(name: "HakuPlay-Lite-0.7.0-x86_64-macOS26.zip", size: 11_200_000, browser_download_url: "https://example.com/intel.zip")
        ]

        let fullAsset = AppUpdateManager.selectAsset(from: assets, edition: .full)
        #expect(fullAsset?.name == "HakuPlay-0.7.0-arm64-macOS27.zip")

        let liteAsset = AppUpdateManager.selectAsset(from: assets, edition: .lite)
        #expect(liteAsset?.name == "HakuPlay-Lite-0.7.0-x86_64-macOS26.zip")

        let json = """
        {
          "tag_name": "v0.7.0",
          "body": "Seamless updates & redesigned upscaling",
          "html_url": "https://github.com/wenkaijie27-rgb/HakuPlay/releases/tag/v0.7.0",
          "published_at": "2026-12-14T12:00:00Z",
          "assets": [
            { "name": "HakuPlay-0.7.0-arm64-macOS27.zip", "size": 11000000, "browser_download_url": "https://example.com/arm.zip" },
            { "name": "HakuPlay-Lite-0.7.0-x86_64-macOS26.zip", "size": 11200000, "browser_download_url": "https://example.com/intel.zip" }
          ]
        }
        """
        let parsed = try AppUpdateManager.parseLatestRelease(data: Data(json.utf8), edition: .full)
        #expect(parsed.version == SemanticVersion(major: 0, minor: 7, patch: 0))
        #expect(parsed.assetName == "HakuPlay-0.7.0-arm64-macOS27.zip")

        let script = AppUpdateManager.makeAtomicSwapAndRelaunchScript(
            oldPID: 4242,
            stagedAppPath: "/tmp/stage/HakuPlay.app",
            targetAppPath: "/Applications/HakuPlay.app",
            stagingDirPath: "/tmp/stage",
            needsAdmin: false
        )
        #expect(script.contains("kill -0 4242"))
        #expect(script.contains("/usr/bin/xattr -cr"))
        #expect(script.contains("open -n '/Applications/HakuPlay.app'"))
    }

    @Test("LocalSigningManager parses authorities and builds persistent keychain signing scripts")
    func testLocalSigningHelpers() {
        let persistentOut = """
        Executable=/Applications/HakuPlay.app/Contents/MacOS/HakuPlay
        Identifier=io.github.hakuplay.HakuPlay
        Authority=HakuPlay Local Dev
        """
        #expect(LocalSigningManager.parseCodesignAuthority(from: persistentOut) == .persistentLocal(identity: "HakuPlay Local Dev"))

        let adHocOut = """
        Identifier=io.github.hakuplay.HakuPlay
        Signature=adhoc
        """
        #expect(LocalSigningManager.parseCodesignAuthority(from: adHocOut) == .adHoc)

        let hashOutput = "Certificate imported\nIDENTITY_HASH=0123456789abcdef0123456789abcdef01234567\n"
        #expect(LocalSigningManager.extractIdentityHash(from: hashOutput) == "0123456789ABCDEF0123456789ABCDEF01234567")

        let ensure = LocalSigningManager.makeEnsureSigningIdentityScript(keychainPath: "/Users/test/Library/Keychains/login.keychain-db")
        #expect(ensure.contains("HakuPlay Local Dev"))
        #expect(ensure.contains("security import"))

        let sign = LocalSigningManager.makeSignAppBundleScript(
            appBundlePath: "/Applications/HakuPlay.app",
            identityHash: "0123456789ABCDEF0123456789ABCDEF01234567",
            keychainPath: "/Users/test/Library/Keychains/login.keychain-db"
        )
        #expect(sign.contains("codesign --verify --deep --strict"))
    }

    @Test("SettingsBackupCodec round-trips settings safely while protecting local API keys by default")
    @MainActor
    func testSettingsBackupRoundTrip() throws {
        let sourceSuite = "haku-backup-src-\(UUID().uuidString)"
        let targetSuite = "haku-backup-dst-\(UUID().uuidString)"
        let sourceDefaults = UserDefaults(suiteName: sourceSuite)!
        let targetDefaults = UserDefaults(suiteName: targetSuite)!
        defer {
            sourceDefaults.removePersistentDomain(forName: sourceSuite)
            targetDefaults.removePersistentDomain(forName: targetSuite)
        }

        let srcSettings = AppSettings(defaults: sourceDefaults)
        srcSettings.appLanguage = .zhHans
        srcSettings.defaultGameSpeed = 2.2
        srcSettings.upscaleStyle = .artworkAndText
        srcSettings.upscaleWindowPreset = .large1_5x
        srcSettings.autoDownloadAppUpdates = false

        var srcTranslation = TranslationSettings(
            endpointURL: "https://api.example.com/v1/chat/completions",
            apiKey: "secret-key-should-stay-redacted",
            modelName: "qwen3:8b",
            targetLanguage: "Simplified Chinese",
            enableLiveFallback: true
        )
        let game1 = GameEntry(
            title: "星屑の冒険者",
            rootPath: "/tmp/demo",
            engine: .rpgMakerMV,
            preferredBackend: .wkWebView,
            defaultSpeed: 1.5,
            isFavorite: true
        )

        let data = try srcSettings.exportBackupData(
            edition: "Apple Silicon · macOS 27",
            appVersion: "0.7.0",
            translationSettings: srcTranslation,
            includeAPIKey: false,
            games: [game1]
        )

        let envelope = try SettingsBackupCodec.decodeBackup(from: data)
        #expect(envelope.translation?.apiKey == nil)

        let dstSettings = AppSettings(defaults: targetDefaults)
        var dstTranslation = TranslationSettings(apiKey: "existing-local-secret")
        let targetGame = GameEntry(
            title: "星屑の冒険者",
            rootPath: "/Users/newmac/Games/demo",
            engine: .rpgMakerMV,
            preferredBackend: .nwjs,
            defaultSpeed: 1.0,
            isFavorite: false
        )

        let imported = try dstSettings.importBackupData(
            data,
            translationSettings: &dstTranslation,
            existingGames: [targetGame]
        )

        #expect(dstSettings.appLanguage == .zhHans)
        #expect(dstSettings.defaultGameSpeed == 2.2)
        #expect(dstSettings.upscaleStyle == .artworkAndText)
        #expect(dstSettings.upscaleWindowPreset == .large1_5x)
        #expect(dstSettings.autoDownloadAppUpdates == false)
        #expect(dstTranslation.modelName == "qwen3:8b")
        #expect(dstTranslation.apiKey == "existing-local-secret")
        #expect(imported.result.matchedGameRecipeCount == 1)
        #expect(imported.updatedGames.first?.isFavorite == true)
        #expect(imported.updatedGames.first?.preferredBackend == .wkWebView)
        #expect(imported.updatedGames.first?.defaultSpeed == 1.5)

        srcTranslation.apiKey = ""
        #expect(throws: SettingsBackupError.self) {
            _ = try SettingsBackupCodec.decodeBackup(from: Data("{\"schemaVersion\":99,\"appEdition\":\"x\",\"appVersion\":\"9.0\",\"exportedAt\":\"2026-12-14T00:00:00Z\",\"settings\":{}}".utf8))
        }
    }

    @Test("UpscalePlanner selects MetalFX 1-pass, 2-pass cascade, Sharp-Bilinear, and Intel FSR1 pipelines accurately")
    func testUpscalePlannerRoutingAndSizing() {
        // 640x480 RPG Maker 2000 pixel art -> auto routes to Sharp-Bilinear Pixel HD
        let pixelPlan = UpscalePlanner.plan(
            style: .auto,
            sourceWidth: 640,
            sourceHeight: 480,
            drawableWidth: 2560,
            drawableHeight: 1920,
            supportsHardwareMetalFX: true,
            engineHint: .rpgMaker2k
        )
        #expect(pixelPlan.pipeline == .sharpBilinearPixel)
        #expect(pixelPlan.outputWidth == 2560)
        #expect(pixelPlan.outputHeight == 1920)

        // 800x600 VN -> 1600x1200 Retina (2.0x) on Apple Silicon -> Single-Pass MetalFX
        let singlePlan = UpscalePlanner.plan(
            style: .auto,
            sourceWidth: 800,
            sourceHeight: 600,
            drawableWidth: 1600,
            drawableHeight: 1200,
            supportsHardwareMetalFX: true,
            engineHint: .kirikiri
        )
        #expect(singlePlan.pipeline == .metalFXSinglePass)
        #expect(singlePlan.outputWidth == 1600)
        #expect(singlePlan.outputHeight == 1200)

        // 640x480 artwork / RGSS (544x416) -> 2176x1664 on Apple Silicon -> auto routes to Two-Pass Cascade MetalFX (not Pixel!)
        let rgssPlan = UpscalePlanner.plan(
            style: .auto,
            sourceWidth: 544,
            sourceHeight: 416,
            drawableWidth: 2176,
            drawableHeight: 1664,
            supportsHardwareMetalFX: true,
            engineHint: .rpgMakerRGSS
        )
        #expect(rgssPlan.pipeline == .metalFXTwoPassCascade)
        #expect(rgssPlan.intermediateWidth == 1088)
        #expect(rgssPlan.intermediateHeight == 832)

        // Explicit retroPixel or <= 384x288 / RPG Maker 2000 routes to Sharp-Bilinear Pixel HD
        let forcedPixelPlan = UpscalePlanner.plan(
            style: .retroPixel,
            sourceWidth: 640,
            sourceHeight: 480,
            drawableWidth: 1920,
            drawableHeight: 1440,
            supportsHardwareMetalFX: true,
            engineHint: .rpgMakerRGSS
        )
        #expect(forcedPixelPlan.pipeline == .sharpBilinearPixel)

        // 800x600 VN -> 1600x1200 on Intel iGPU without MetalFX -> FSR 1.0 EASU + RCAS
        let intelPlan = UpscalePlanner.plan(
            style: .auto,
            sourceWidth: 800,
            sourceHeight: 600,
            drawableWidth: 1600,
            drawableHeight: 1200,
            supportsHardwareMetalFX: false,
            engineHint: .kirikiri
        )
        #expect(intelPlan.pipeline == .fsr1EASURCAS)
        #expect(intelPlan.outputWidth == 1600)
        #expect(intelPlan.outputHeight == 1200)

        // Logical window presets preserve exact aspect ratio & clamp to screen visibleFrame
        let screenRect = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let nativeSize = UpscalePlanner.targetWindowContentSize(
            sourceLogicalSize: CGSize(width: 800, height: 600),
            preset: .nativeSizeRetina,
            visibleScreenFrame: screenRect,
            toolbarHeight: 46
        )
        #expect(nativeSize.width == 800)
        #expect(nativeSize.height == 646)

        let largeSize = UpscalePlanner.targetWindowContentSize(
            sourceLogicalSize: CGSize(width: 800, height: 600),
            preset: .large1_5x,
            visibleScreenFrame: screenRect,
            toolbarHeight: 46
        )
        #expect(largeSize.width > nativeSize.width)
        #expect(largeSize.height <= screenRect.height)
    }

    @Test("Localized enum helpers return clean Simplified Chinese and English labels")
    func testLocalizedEnumLabels() {
        #expect(TextEncodingPreference.auto.localizedDisplayName(.zhHans) == "自动识别")
        #expect(LocalePreset.auto.localizedDisplayName(.zhHans) == "跟随系统自动切换")
        #expect(WinePrefixMode.shared.localizedDisplayName(.zhHans).contains("共享容器"))
        let managed = ResolvedRuntime(descriptor: RuntimeRegistry.descriptors[1], executableURL: nil, sourceDescription: "HakuPlay Managed")
        #expect(managed.localizedSourceDescription(.zhHans) == "HakuPlay 已托管")
    }

    @Test("SaveSnapshot localizes auto-backup labels and dates in ZH and EN")
    func testSaveSnapshotLocalization() {
        let now = Date(timeIntervalSince1970: 1_797_300_000)
        let preTrainer = SaveSnapshot(label: "Pre-Trainer Auto Backup", createdAt: now, fileCount: 2, sizeBytes: 1024, folderName: "s1")
        let beforeRestore = SaveSnapshot(label: "Auto-backup before restore", createdAt: now, fileCount: 1, sizeBytes: 512, folderName: "s2")
        let generic = SaveSnapshot(label: "Snapshot", createdAt: now, fileCount: 1, sizeBytes: 256, folderName: "s3")
        let custom = SaveSnapshot(label: "Before Boss Fight", createdAt: now, fileCount: 3, sizeBytes: 4096, folderName: "s4")

        #expect(preTrainer.localizedLabel(.zhHans) == "修改器修改前自动快照")
        #expect(preTrainer.localizedLabel(.en) == "Pre-Trainer Auto Backup")
        #expect(beforeRestore.localizedLabel(.zhHans) == "还原前自动备份")
        #expect(beforeRestore.localizedLabel(.en) == "Auto-backup before restore")
        #expect(generic.localizedLabel(.zhHans) == "存档快照")
        #expect(custom.localizedLabel(.zhHans) == "Before Boss Fight")

        let zhDate = preTrainer.formattedCreatedAt(.zhHans)
        let enDate = preTrainer.formattedCreatedAt(.en)
        #expect(zhDate.contains("年") || zhDate.contains("月"))
        #expect(!enDate.isEmpty && enDate != zhDate)
    }

    @Test("AppUpdateManager maps GitHub rate limit and network errors to localized messages")
    func testAppUpdateFriendlyErrors() {
        let rateLimitErr = NSError(domain: "HakuPlayUpdate", code: 403, userInfo: [NSLocalizedDescriptionKey: "GitHub API HTTP 403"])
        let tooManyErr = NSError(domain: "HakuPlayUpdate", code: 429, userInfo: [NSLocalizedDescriptionKey: "GitHub API HTTP 429"])
        let notFoundErr = NSError(domain: "HakuPlayUpdate", code: 404, userInfo: [NSLocalizedDescriptionKey: "GitHub API HTTP 404"])
        let timeoutErr = URLError(.timedOut)

        #expect(AppUpdateManager.friendlyErrorMessage(for: rateLimitErr, language: .zhHans).contains("限流"))
        #expect(AppUpdateManager.friendlyErrorMessage(for: tooManyErr, language: .en).contains("rate limit"))
        #expect(AppUpdateManager.friendlyErrorMessage(for: notFoundErr, language: .zhHans).contains("Release"))
        #expect(AppUpdateManager.friendlyErrorMessage(for: timeoutErr, language: .zhHans).contains("网络"))
        #expect(AppUpdateManager.friendlyErrorMessage(for: timeoutErr, language: .en).contains("timeout"))
    }
}
