import Foundation

public enum EngineTier: String, Codable, Sendable, Hashable, CaseIterable {
    case tier1Native
    case tier2Modular
    case tier3Windows

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        if raw == "tier3Planned" {
            self = .tier3Windows
        } else if let known = EngineTier(rawValue: raw) {
            self = known
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown EngineTier: \(raw)")
        }
    }

    public var displayName: String {
        switch self {
        case .tier1Native: return "Tier 1 · Native"
        case .tier2Modular: return "Tier 2 · Modular"
        case .tier3Windows: return "Tier 3 · Windows (Micro-Wine)"
        }
    }
}

public enum RuntimeBackend: String, Codable, CaseIterable, Identifiable, Sendable, Hashable {
    case wkWebView
    case nwjs
    case mkxpZ
    case easyRPG
    case kirikiriSDL2
    case onscripterYuri
    case renpySDK
    case ruffle
    case microWine

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        if raw == "winePlanned" {
            self = .microWine
        } else if let known = RuntimeBackend(rawValue: raw) {
            self = known
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown RuntimeBackend: \(raw)")
        }
    }

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .wkWebView: return "Haku WebRuntime (WKWebView)"
        case .nwjs: return "NW.js"
        case .mkxpZ: return "mkxp-z"
        case .easyRPG: return "EasyRPG Player"
        case .kirikiriSDL2: return "KirikiriSDL2"
        case .onscripterYuri: return "ONScripter-Yuri"
        case .renpySDK: return "Ren'Py SDK"
        case .ruffle: return "Ruffle"
        case .microWine: return "Micro-Wine (CrossOver wine32on64)"
        }
    }

    public var shortBadgeName: String {
        switch self {
        case .wkWebView: return "WKWebView"
        case .nwjs: return "NW.js"
        case .mkxpZ: return "mkxp-z"
        case .easyRPG: return "EasyRPG"
        case .kirikiriSDL2: return "KirikiriSDL2"
        case .onscripterYuri: return "ONS-Yuri"
        case .renpySDK: return "Ren'Py"
        case .ruffle: return "Ruffle"
        case .microWine: return "Micro-Wine"
        }
    }

    public var tier: EngineTier {
        switch self {
        case .wkWebView, .easyRPG, .mkxpZ, .kirikiriSDL2, .onscripterYuri, .ruffle:
            return .tier1Native
        case .nwjs, .renpySDK:
            return .tier2Modular
        case .microWine:
            return .tier3Windows
        }
    }

    public var isBuiltIn: Bool {
        self == .wkWebView
    }
}

public enum GameEngine: String, Codable, CaseIterable, Identifiable, Sendable, Hashable {
    case rpgMakerMV
    case rpgMakerMZ
    case rpgMakerRGSS
    case rpgMaker2k
    case kirikiri
    case onscripter
    case tyrano
    case renpy
    case flash
    case html5
    case windowsNative

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .rpgMakerMV: return "RPG Maker MV"
        case .rpgMakerMZ: return "RPG Maker MZ"
        case .rpgMakerRGSS: return "RPG Maker XP / VX / Ace"
        case .rpgMaker2k: return "RPG Maker 2000 / 2003"
        case .kirikiri: return "KiriKiri2 / KiriKiriZ"
        case .onscripter: return "ONScripter / NScripter"
        case .tyrano: return "TyranoScript"
        case .renpy: return "Ren'Py"
        case .flash: return "Adobe Flash"
        case .html5: return "HTML5 / Construct"
        case .windowsNative: return "Windows Native (.exe)"
        }
    }

    public var shortBadge: String {
        switch self {
        case .rpgMakerMV: return "MV"
        case .rpgMakerMZ: return "MZ"
        case .rpgMakerRGSS: return "RGSS"
        case .rpgMaker2k: return "2k/2k3"
        case .kirikiri: return "KRKR"
        case .onscripter: return "ONS"
        case .tyrano: return "Tyrano"
        case .renpy: return "Ren'Py"
        case .flash: return "Flash"
        case .html5: return "HTML5"
        case .windowsNative: return "Win32"
        }
    }

    public var tier: EngineTier {
        switch self {
        case .rpgMakerMV, .rpgMakerMZ, .rpgMakerRGSS, .rpgMaker2k, .kirikiri, .onscripter, .tyrano, .flash, .html5:
            return .tier1Native
        case .renpy:
            return .tier2Modular
        case .windowsNative:
            return .tier3Windows
        }
    }

    public var symbolName: String {
        switch self {
        case .rpgMakerMV, .rpgMakerMZ, .rpgMakerRGSS, .rpgMaker2k:
            return "gamecontroller.fill"
        case .kirikiri, .onscripter, .tyrano, .renpy:
            return "book.closed.fill"
        case .flash:
            return "bolt.fill"
        case .html5:
            return "globe"
        case .windowsNative:
            return "pc"
        }
    }

    public var defaultBackend: RuntimeBackend {
        switch self {
        case .rpgMakerMV, .rpgMakerMZ, .tyrano, .html5:
            return .wkWebView
        case .rpgMakerRGSS:
            return .mkxpZ
        case .rpgMaker2k:
            return .easyRPG
        case .kirikiri:
            return .kirikiriSDL2
        case .onscripter:
            return .onscripterYuri
        case .renpy:
            return .renpySDK
        case .flash:
            return .ruffle
        case .windowsNative:
            return .microWine
        }
    }

    public var supportedBackends: [RuntimeBackend] {
        switch self {
        case .rpgMakerMV, .rpgMakerMZ:
            return [.wkWebView, .nwjs, .microWine]
        case .tyrano, .html5:
            return [.wkWebView, .nwjs]
        case .rpgMakerRGSS:
            return [.mkxpZ, .microWine]
        case .rpgMaker2k:
            return [.easyRPG, .microWine]
        case .kirikiri:
            return [.kirikiriSDL2, .microWine]
        case .onscripter:
            return [.onscripterYuri, .microWine]
        case .renpy:
            return [.renpySDK]
        case .flash:
            return [.ruffle]
        case .windowsNative:
            return [.microWine]
        }
    }
}

public enum TextEncodingPreference: String, Codable, CaseIterable, Identifiable, Sendable, Hashable {
    case auto
    case shiftJIS
    case gbk
    case utf8

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .auto: return "Auto"
        case .shiftJIS: return "Shift-JIS (Japanese)"
        case .gbk: return "GBK / GB18030 (Chinese)"
        case .utf8: return "UTF-8"
        }
    }
}

public enum LocalePreset: String, Codable, CaseIterable, Identifiable, Sendable, Hashable {
    case auto
    case jaJP
    case zhCN
    case enUS

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .auto: return "System Auto"
        case .jaJP: return "ja_JP.UTF-8 (Japanese)"
        case .zhCN: return "zh_CN.UTF-8 (Chinese)"
        case .enUS: return "en_US.UTF-8 (English)"
        }
    }

    public var lcAllValue: String? {
        switch self {
        case .auto: return nil
        case .jaJP: return "ja_JP.UTF-8"
        case .zhCN: return "zh_CN.UTF-8"
        case .enUS: return "en_US.UTF-8"
        }
    }
}

public enum WineGraphicsBackend: String, Codable, CaseIterable, Identifiable, Sendable, Hashable {
    case auto
    case dxmt
    case wined3d

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .auto: return "Auto (DXMT if installed)"
        case .dxmt: return "DXMT (Direct3D 10/11 → Metal)"
        case .wined3d: return "WineD3D (OpenGL / DirectDraw)"
        }
    }
}

public enum WinePrefixMode: String, Codable, CaseIterable, Identifiable, Sendable, Hashable {
    case shared
    case isolated

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .shared: return "Shared Container (Lightweight)"
        case .isolated: return "Isolated Per-Game Prefix"
        }
    }
}

public enum WineWindowsVersion: String, Codable, CaseIterable, Identifiable, Sendable, Hashable {
    case win10
    case win7
    case winxp

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .win10: return "Windows 10"
        case .win7: return "Windows 7"
        case .winxp: return "Windows XP"
        }
    }
}

public struct WineGameConfig: Codable, Sendable, Hashable {
    public var graphicsBackend: WineGraphicsBackend
    public var prefixMode: WinePrefixMode
    public var windowsVersion: WineWindowsVersion
    public var enableESync: Bool
    public var enableRetinaMode: Bool
    public var virtualDesktop: String?
    public var dllOverrides: String

    public init(
        graphicsBackend: WineGraphicsBackend = .auto,
        prefixMode: WinePrefixMode = .shared,
        windowsVersion: WineWindowsVersion = .win10,
        enableESync: Bool = true,
        enableRetinaMode: Bool = false,
        virtualDesktop: String? = nil,
        dllOverrides: String = ""
    ) {
        self.graphicsBackend = graphicsBackend
        self.prefixMode = prefixMode
        self.windowsVersion = windowsVersion
        self.enableESync = enableESync
        self.enableRetinaMode = enableRetinaMode
        self.virtualDesktop = virtualDesktop
        self.dllOverrides = dllOverrides
    }
}

public struct GameEntry: Identifiable, Codable, Sendable, Hashable {
    public let id: UUID
    public var title: String
    public var rootPath: String
    public var engine: GameEngine
    public var subEngineDetail: String?
    public var preferredBackend: RuntimeBackend
    public var entryRelativePath: String?
    public var iconRelativePath: String?
    public var localePreset: LocalePreset
    public var encodingPreference: TextEncodingPreference
    public var customArguments: [String]
    public var mtoolDictionaryPath: String?
    public var warnings: [String]
    public var wineConfig: WineGameConfig?
    public var isFavorite: Bool
    public var playTimeSeconds: TimeInterval
    public var lastPlayedAt: Date?
    public var addedAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        rootPath: String,
        engine: GameEngine,
        subEngineDetail: String? = nil,
        preferredBackend: RuntimeBackend? = nil,
        entryRelativePath: String? = nil,
        iconRelativePath: String? = nil,
        localePreset: LocalePreset = .auto,
        encodingPreference: TextEncodingPreference = .auto,
        customArguments: [String] = [],
        mtoolDictionaryPath: String? = nil,
        warnings: [String] = [],
        wineConfig: WineGameConfig? = nil,
        isFavorite: Bool = false,
        playTimeSeconds: TimeInterval = 0,
        lastPlayedAt: Date? = nil,
        addedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.rootPath = rootPath
        self.engine = engine
        self.subEngineDetail = subEngineDetail
        self.preferredBackend = preferredBackend ?? engine.defaultBackend
        self.entryRelativePath = entryRelativePath
        self.iconRelativePath = iconRelativePath
        self.localePreset = localePreset
        self.encodingPreference = encodingPreference
        self.customArguments = customArguments
        self.mtoolDictionaryPath = mtoolDictionaryPath
        self.warnings = warnings
        self.wineConfig = wineConfig
        self.isFavorite = isFavorite
        self.playTimeSeconds = playTimeSeconds
        self.lastPlayedAt = lastPlayedAt
        self.addedAt = addedAt
    }

    public var rootURL: URL {
        URL(fileURLWithPath: rootPath)
    }

    public var iconURL: URL? {
        guard let iconRelativePath, !iconRelativePath.isEmpty else { return nil }
        return rootURL.appendingPathComponent(iconRelativePath)
    }

    /// Returns only warnings relevant to the currently selected backend, hiding legacy fallback hints once resolved.
    public var activeWarnings: [String] {
        warnings.filter { warning in
            let lower = warning.lowercased()
            if preferredBackend == .microWine {
                let resolvedByMicroWine = [
                    "switch backend to micro-wine",
                    "auto-routed to micro-wine",
                    "runs via tier 3 micro-wine",
                    "kirikirisdl2 cannot load",
                    "mkxp-z hits a win32api error"
                ]
                if resolvedByMicroWine.contains(where: { lower.contains($0) }) {
                    return false
                }
            }
            if preferredBackend == .nwjs, lower.contains("recommended backend: nw.js") {
                return false
            }
            return true
        }
    }
}

public struct RuntimeDescriptor: Identifiable, Sendable, Hashable {
    public let id: RuntimeBackend
    public let name: String
    public let description: String
    public let license: String
    public let homepageURL: String
    public let releasesURL: String
    public let supportedEngines: [GameEngine]
    public let isBuiltIn: Bool
    public let appleSiliconNative: Bool
    public let intelSupported: Bool
    public let executableNames: [String]
    public let knownAppBundlePaths: [String]

    public init(
        id: RuntimeBackend,
        name: String,
        description: String,
        license: String,
        homepageURL: String,
        releasesURL: String,
        supportedEngines: [GameEngine],
        isBuiltIn: Bool,
        appleSiliconNative: Bool,
        intelSupported: Bool,
        executableNames: [String],
        knownAppBundlePaths: [String]
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.license = license
        self.homepageURL = homepageURL
        self.releasesURL = releasesURL
        self.supportedEngines = supportedEngines
        self.isBuiltIn = isBuiltIn
        self.appleSiliconNative = appleSiliconNative
        self.intelSupported = intelSupported
        self.executableNames = executableNames
        self.knownAppBundlePaths = knownAppBundlePaths
    }
}
