import Foundation
import Testing
@testable import HakuCore

@Suite("RuntimeInstaller & HardwareProfile Tests")
struct RuntimeInstallerTests {
    @Test("Selects arm64 or universal macOS asset for Apple Silicon and rejects non-macOS binaries")
    func selectsAppleSiliconAsset() {
        let assets = [
            ReleaseAsset(name: "ruffle-nightly-windows-x86_64.zip", downloadURL: URL(string: "https://example.com/win.zip")!),
            ReleaseAsset(name: "ruffle-nightly-linux-x86_64.tar.gz", downloadURL: URL(string: "https://example.com/linux.tar.gz")!),
            ReleaseAsset(name: "ruffle-nightly-macos-x86_64.tar.gz", downloadURL: URL(string: "https://example.com/mac-x64.tar.gz")!),
            ReleaseAsset(name: "ruffle-nightly-macos-universal.dmg", downloadURL: URL(string: "https://example.com/mac-uni.dmg")!)
        ]

        let selectedARM = RuntimeInstallCatalog.selectBestAsset(from: assets, backend: .ruffle, preferARM64: true)
        #expect(selectedARM?.name == "ruffle-nightly-macos-universal.dmg")
    }

    @Test("Prefers arm64 over x86_64 on Apple Silicon and excludes arm64 on Intel")
    func differentiatesARM64AndIntelAssets() {
        let assets = [
            ReleaseAsset(name: "krkrsdl2-macos-x86_64.zip", downloadURL: URL(string: "https://example.com/x64.zip")!),
            ReleaseAsset(name: "krkrsdl2-macos-arm64.zip", downloadURL: URL(string: "https://example.com/arm64.zip")!),
            ReleaseAsset(name: "krkrsdl2-macos-arm64-dsym.zip", downloadURL: URL(string: "https://example.com/dsym.zip")!)
        ]

        let armChoice = RuntimeInstallCatalog.selectBestAsset(from: assets, backend: .kirikiriSDL2, preferARM64: true)
        #expect(armChoice?.name == "krkrsdl2-macos-arm64.zip")

        let intelChoice = RuntimeInstallCatalog.selectBestAsset(from: assets, backend: .kirikiriSDL2, preferARM64: false)
        #expect(intelChoice?.name == "krkrsdl2-macos-x86_64.zip")
    }

    @Test("Matches real-world mkxp-z nightly.link, krkrsdl2 appbundle, and raw ONScripter-Yuri darwin binaries")
    func matchesRealWorldRuntimeAssets() {
        let mkxpAssets = [
            ReleaseAsset(name: "mkxp-z.macos.arm64.app.dev-a8f9d9e.zip", downloadURL: URL(string: "https://nightly.link/a.zip")!),
            ReleaseAsset(name: "mkxp-z.macos.arm64.standalone.dev-a8f9d9e.zip", downloadURL: URL(string: "https://nightly.link/b.zip")!),
            ReleaseAsset(name: "mkxp-z.macos.x86_64.app.dev-a8f9d9e.zip", downloadURL: URL(string: "https://nightly.link/c.zip")!),
            ReleaseAsset(name: "mkxp-z.windows.cross.x86_64.dev-a8f9d9e.zip", downloadURL: URL(string: "https://nightly.link/d.zip")!)
        ]
        #expect(RuntimeInstallCatalog.selectBestAsset(from: mkxpAssets, backend: .mkxpZ, preferARM64: true)?.name == "mkxp-z.macos.arm64.app.dev-a8f9d9e.zip")
        #expect(RuntimeInstallCatalog.selectBestAsset(from: mkxpAssets, backend: .mkxpZ, preferARM64: false)?.name == "mkxp-z.macos.x86_64.app.dev-a8f9d9e.zip")

        let krkrAssets = [
            ReleaseAsset(name: "krkrsdl2-ios-appbundle.zip", downloadURL: URL(string: "https://example.com/ios.zip")!),
            ReleaseAsset(name: "krkrsdl2-macos-appbundle.zip", downloadURL: URL(string: "https://example.com/macapp.zip")!),
            ReleaseAsset(name: "krkrsdl2-macos.zip", downloadURL: URL(string: "https://example.com/mac.zip")!)
        ]
        #expect(RuntimeInstallCatalog.selectBestAsset(from: krkrAssets, backend: .kirikiriSDL2, preferARM64: true)?.name == "krkrsdl2-macos-appbundle.zip")

        let onsAssets = [
            ReleaseAsset(name: "onsyuri_v0.7.7beta_android.apk", downloadURL: URL(string: "https://example.com/a.apk")!),
            ReleaseAsset(name: "onsyuri_v0.7.7beta_arm64_linux", downloadURL: URL(string: "https://example.com/l")!),
            ReleaseAsset(name: "onsyuri_v0.7.7beta_aarch64_darwin", downloadURL: URL(string: "https://example.com/mac")!)
        ]
        #expect(RuntimeInstallCatalog.selectBestAsset(from: onsAssets, backend: .onscripterYuri, preferARM64: true)?.name == "onsyuri_v0.7.7beta_aarch64_darwin")
    }

    @Test("Parses NW.js versions.json and Ren'Py latest.html download URLs")
    func parsesNWJSAndRenpy() {
        let versionsJSON = Data("""
        {"latest":"v0.121.0","stable":"v0.121.0"}
        """.utf8)
        let nwArm = RuntimeInstallCatalog.parseNWJSDownloadURL(versionsJSON: versionsJSON, preferARM64: true)
        let nwIntel = RuntimeInstallCatalog.parseNWJSDownloadURL(versionsJSON: versionsJSON, preferARM64: false)
        #expect(nwArm?.downloadURL.absoluteString == "https://dl.nwjs.io/v0.121.0/nwjs-v0.121.0-osx-arm64.zip")
        #expect(nwIntel?.downloadURL.absoluteString == "https://dl.nwjs.io/v0.121.0/nwjs-v0.121.0-osx-x64.zip")

        let renpyHTML = """
        <a href="https://www.renpy.org/dl/8.6.2/renpy-8.6.2-sdk.zip">SDK</a>
        """
        let renpyAsset = RuntimeInstallCatalog.parseRenpySDKAsset(latestHTML: renpyHTML)
        #expect(renpyAsset?.downloadURL.absoluteString == "https://www.renpy.org/dl/8.6.2/renpy-8.6.2-sdk.zip")
    }

    @Test("HardwareProfile and RuntimeBackend badge sanity")
    func hardwareProfileAndBadgesSanity() {
        let profile = HardwareProfile.current()
        #expect(!profile.architecture.isEmpty)
        #expect(profile.physicalMemoryGB >= 1)
        #expect(!profile.editionLabel.isEmpty)

        for backend in RuntimeBackend.allCases {
            #expect(!backend.shortBadgeName.isEmpty)
        }
    }
}
