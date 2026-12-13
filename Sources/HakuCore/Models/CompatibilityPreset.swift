import Foundation

public struct CompatibilityPreset: Identifiable, Sendable, Hashable {
    public let id: String
    public let title: String
    public let summary: String
    public let backend: RuntimeBackend
    public let localePreset: LocalePreset
    public let encodingPreference: TextEncodingPreference
    public let wineConfig: WineGameConfig?

    public init(
        id: String,
        title: String,
        summary: String,
        backend: RuntimeBackend,
        localePreset: LocalePreset,
        encodingPreference: TextEncodingPreference,
        wineConfig: WineGameConfig? = nil
    ) {
        self.id = id
        self.title = title
        self.summary = summary
        self.backend = backend
        self.localePreset = localePreset
        self.encodingPreference = encodingPreference
        self.wineConfig = wineConfig
    }

    public func apply(to game: inout GameEntry) {
        if game.engine.supportedBackends.contains(backend) {
            game.preferredBackend = backend
        } else {
            game.preferredBackend = game.engine.supportedBackends.first ?? backend
        }
        game.localePreset = localePreset
        game.encodingPreference = encodingPreference
        if let wineConfig {
            game.wineConfig = wineConfig
        }
    }
}

public enum CompatibilityPresetCatalog {
    public static let presets: [CompatibilityPreset] = [
        CompatibilityPreset(
            id: "krkr-cn-dll",
            title: "KiriKiri2 Chinese (DLL + WineD3D)",
            summary: "Micro-Wine + zh_CN locale + WineD3D for Chinese-localized KiriKiri2/Z visual novels with .dll plugins.",
            backend: .microWine,
            localePreset: .zhCN,
            encodingPreference: .gbk,
            wineConfig: WineGameConfig(
                graphicsBackend: .wined3d,
                prefixMode: .shared,
                windowsVersion: .win10,
                enableESync: true,
                enableRetinaMode: false
            )
        ),
        CompatibilityPreset(
            id: "krkr-jp-dll",
            title: "KiriKiri2 Japanese (DLL + Shift-JIS)",
            summary: "Micro-Wine + ja_JP locale + WineD3D for original Japanese KiriKiri2/Z games.",
            backend: .microWine,
            localePreset: .jaJP,
            encodingPreference: .shiftJIS,
            wineConfig: WineGameConfig(
                graphicsBackend: .wined3d,
                prefixMode: .shared,
                windowsVersion: .win10,
                enableESync: true,
                enableRetinaMode: false
            )
        ),
        CompatibilityPreset(
            id: "rgss-win32-cn",
            title: "RPG Maker RGSS Win32API (Micro-Wine)",
            summary: "Micro-Wine + WineD3D + zh_CN for RPG Maker XP/VX/Ace games relying on kernel32 or CAMouse.dll.",
            backend: .microWine,
            localePreset: .zhCN,
            encodingPreference: .gbk,
            wineConfig: WineGameConfig(
                graphicsBackend: .wined3d,
                prefixMode: .shared,
                windowsVersion: .win7,
                enableESync: true,
                enableRetinaMode: false
            )
        ),
        CompatibilityPreset(
            id: "unity-3d-dxmt",
            title: "Unity / Direct3D 11 (DXMT Metal)",
            summary: "Micro-Wine + DXMT (D3D10/11 → Metal) + ESync for 3D Windows PC games on Apple Silicon.",
            backend: .microWine,
            localePreset: .auto,
            encodingPreference: .auto,
            wineConfig: WineGameConfig(
                graphicsBackend: .dxmt,
                prefixMode: .shared,
                windowsVersion: .win10,
                enableESync: true,
                enableRetinaMode: false
            )
        ),
        CompatibilityPreset(
            id: "classic-ddraw-windowed",
            title: "Classic Win32 Safe Windowed (1280x720)",
            summary: "Micro-Wine + Windows 7 + Virtual Desktop 1280x720 + ESync OFF for older Wolf RPG / Siglus / BGI titles.",
            backend: .microWine,
            localePreset: .jaJP,
            encodingPreference: .shiftJIS,
            wineConfig: WineGameConfig(
                graphicsBackend: .wined3d,
                prefixMode: .isolated,
                windowsVersion: .win7,
                enableESync: false,
                enableRetinaMode: false,
                virtualDesktop: "1280x720"
            )
        )
    ]
}
