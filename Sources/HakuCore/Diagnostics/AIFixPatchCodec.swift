import Foundation

public struct AIFixWebRuntimeChanges: Codable, Sendable, Equatable {
    public var enableMissingImageGuard: Bool?
    public var enableAudioSiblingFallback: Bool?

    public init(enableMissingImageGuard: Bool? = nil, enableAudioSiblingFallback: Bool? = nil) {
        self.enableMissingImageGuard = enableMissingImageGuard
        self.enableAudioSiblingFallback = enableAudioSiblingFallback
    }
}

public struct AIFixGameChanges: Codable, Sendable, Equatable {
    public var preferredBackend: RuntimeBackend?
    public var wineGraphicsBackend: WineGraphicsBackend?
    public var winePrefixMode: WinePrefixMode?
    public var wineWindowsVersion: WineWindowsVersion?
    public var wineLocale: LocalePreset?
    public var wineEnableESync: Bool?
    public var wineEnableRetinaMode: Bool?
    public var wineMouseWarpOverride: WineMouseWarpOverride?
    public var dxmtMetalFXMode: DXMTMetalFXSwapchainMode?
    public var textEncoding: TextEncodingPreference?
    public var enhancementMode: EnhancementMode?
    public var enhancementLimit: EnhancementLimit?
    public var easyRPG: EasyRPGOverrides?
    public var mkxpZ: MkxpZOverrides?
    public var kirikiriSDL2: KirikiriSDL2Overrides?
    public var onscripter: ONScripterOverrides?
    public var ruffle: RuffleOverrides?
    public var renpy: RenpyOverrides?
    public var nwjs: NWJSOverrides?
    public var webRuntime: AIFixWebRuntimeChanges?
    public var customEnvironment: [String: String]?

    public init(
        preferredBackend: RuntimeBackend? = nil,
        wineGraphicsBackend: WineGraphicsBackend? = nil,
        winePrefixMode: WinePrefixMode? = nil,
        wineWindowsVersion: WineWindowsVersion? = nil,
        wineLocale: LocalePreset? = nil,
        wineEnableESync: Bool? = nil,
        wineEnableRetinaMode: Bool? = nil,
        wineMouseWarpOverride: WineMouseWarpOverride? = nil,
        dxmtMetalFXMode: DXMTMetalFXSwapchainMode? = nil,
        textEncoding: TextEncodingPreference? = nil,
        enhancementMode: EnhancementMode? = nil,
        enhancementLimit: EnhancementLimit? = nil,
        easyRPG: EasyRPGOverrides? = nil,
        mkxpZ: MkxpZOverrides? = nil,
        kirikiriSDL2: KirikiriSDL2Overrides? = nil,
        onscripter: ONScripterOverrides? = nil,
        ruffle: RuffleOverrides? = nil,
        renpy: RenpyOverrides? = nil,
        nwjs: NWJSOverrides? = nil,
        webRuntime: AIFixWebRuntimeChanges? = nil,
        customEnvironment: [String: String]? = nil
    ) {
        self.preferredBackend = preferredBackend
        self.wineGraphicsBackend = wineGraphicsBackend
        self.winePrefixMode = winePrefixMode
        self.wineWindowsVersion = wineWindowsVersion
        self.wineLocale = wineLocale
        self.wineEnableESync = wineEnableESync
        self.wineEnableRetinaMode = wineEnableRetinaMode
        self.wineMouseWarpOverride = wineMouseWarpOverride
        self.dxmtMetalFXMode = dxmtMetalFXMode
        self.textEncoding = textEncoding
        self.enhancementMode = enhancementMode
        self.enhancementLimit = enhancementLimit
        self.easyRPG = easyRPG
        self.mkxpZ = mkxpZ
        self.kirikiriSDL2 = kirikiriSDL2
        self.onscripter = onscripter
        self.ruffle = ruffle
        self.renpy = renpy
        self.nwjs = nwjs
        self.webRuntime = webRuntime
        self.customEnvironment = customEnvironment
    }
}

public struct AIFixPatchDocument: Codable, Sendable, Equatable {
    public var schemaVersion: Int
    public var targetGameID: String?
    public var targetGameTitle: String?
    public var summary: String?
    public var rationale: String?
    public var gameChanges: AIFixGameChanges?

    public init(
        schemaVersion: Int = 1,
        targetGameID: String? = nil,
        targetGameTitle: String? = nil,
        summary: String? = nil,
        rationale: String? = nil,
        gameChanges: AIFixGameChanges? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.targetGameID = targetGameID
        self.targetGameTitle = targetGameTitle
        self.summary = summary
        self.rationale = rationale
        self.gameChanges = gameChanges
    }
}

public struct AIFixFieldDiff: Identifiable, Codable, Sendable, Equatable {
    public var id: String { fieldKey }
    public let fieldKey: String
    public let labelZh: String
    public let labelEn: String
    public let beforeValue: String
    public let afterValue: String

    public init(fieldKey: String, labelZh: String, labelEn: String, beforeValue: String, afterValue: String) {
        self.fieldKey = fieldKey
        self.labelZh = labelZh
        self.labelEn = labelEn
        self.beforeValue = beforeValue
        self.afterValue = afterValue
    }

    public func localizedLabel(_ lang: AppLanguage) -> String {
        L10n.t(labelZh, labelEn, lang)
    }
}

public struct AIFixPatchPreview: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let document: AIFixPatchDocument
    public let targetGameID: UUID
    public let targetGameTitle: String
    public let diffs: [AIFixFieldDiff]
    public let rejectedFields: [String]
    public let warnings: [String]
    public let sourceLabel: String

    public init(
        id: UUID = UUID(),
        document: AIFixPatchDocument,
        targetGameID: UUID,
        targetGameTitle: String,
        diffs: [AIFixFieldDiff],
        rejectedFields: [String],
        warnings: [String],
        sourceLabel: String
    ) {
        self.id = id
        self.document = document
        self.targetGameID = targetGameID
        self.targetGameTitle = targetGameTitle
        self.diffs = diffs
        self.rejectedFields = rejectedFields
        self.warnings = warnings
        self.sourceLabel = sourceLabel
    }
}

public enum AIFixPatchError: LocalizedError, Sendable {
    case invalidJSON(String)
    case missingSchemaVersion
    case unparseableJSONObject
    case unsupportedSchemaVersion(Int)
    case targetGameNotFound(String)

    public var errorDescription: String? {
        localizedMessage(.en)
    }

    public func localizedMessage(_ lang: AppLanguage) -> String {
        switch self {
        case .unparseableJSONObject:
            return L10n.t(
                "无法解析 playfolio-fix.json：输入内容中没有有效的 JSON 对象。",
                "Invalid playfolio-fix.json: Could not parse a JSON object from input.",
                lang
            )
        case .missingSchemaVersion:
            return L10n.t(
                "无效的 playfolio-fix.json：缺少整数类型的 schemaVersion 字段（应为 1）。",
                "Invalid playfolio-fix.json: Missing integer field 'schemaVersion'.",
                lang
            )
        case .invalidJSON(let detail):
            return L10n.t(
                "无效的 playfolio-fix.json：\(detail)",
                "Invalid playfolio-fix.json: \(detail)",
                lang
            )
        case .unsupportedSchemaVersion(let version):
            return L10n.t(
                "不支持的 schemaVersion：\(version)（仅支持 1）。",
                "Unsupported schemaVersion \(version) (expected 1).",
                lang
            )
        case .targetGameNotFound(let desc):
            return L10n.t(
                "未能在游戏库中匹配目标游戏：\(desc)",
                "Could not match target game: \(desc)",
                lang
            )
        }
    }
}

public enum AIFixPatchCodec {
    private nonisolated static let allowedTopLevelKeys: Set<String> = [
        "schemaVersion", "targetGameID", "targetGameTitle", "summary", "rationale", "gameChanges"
    ]
    private nonisolated static let allowedGameChangeKeys: Set<String> = [
        "preferredBackend", "wineGraphicsBackend", "winePrefixMode", "wineWindowsVersion",
        "wineLocale", "wineEnableESync", "wineEnableRetinaMode", "wineMouseWarpOverride",
        "dxmtMetalFXMode", "textEncoding", "enhancementMode", "enhancementLimit",
        "easyRPG", "mkxpZ", "kirikiriSDL2", "onscripter", "ruffle", "renpy", "nwjs",
        "webRuntime", "customEnvironment"
    ]
    private nonisolated static let allowedWebRuntimeKeys: Set<String> = [
        "enableMissingImageGuard", "enableAudioSiblingFallback"
    ]
    private nonisolated static let allowedEasyRPGKeys: Set<String> = [
        "pauseOnFocusLost", "vsync", "fpsLimit", "disableAudio", "disableRTP"
    ]
    private nonisolated static let allowedMkxpZKeys: Set<String> = [
        "smoothScaling", "vsync", "fixedAspectRatio", "frameSkip", "solidFonts"
    ]
    private nonisolated static let allowedKirikiriKeys: Set<String> = [
        "renderer", "highDPI"
    ]
    private nonisolated static let allowedONScripterKeys: Set<String> = [
        "renderFontOutline", "wheelDownAdvance", "disableVideo"
    ]
    private nonisolated static let allowedRuffleKeys: Set<String> = [
        "quality", "scaleMode", "powerPreference"
    ]
    private nonisolated static let allowedRenpyKeys: Set<String> = [
        "renderer", "glVSync", "performanceTest"
    ]
    private nonisolated static let allowedNWJSKeys: Set<String> = [
        "disableGPU", "isolateUserDataDir", "ignoreGPUBlocklist"
    ]

    public nonisolated static func extractJSONPayload(from rawInput: String) -> String {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }

        // Prefer fenced ```json ... ``` blocks first.
        if let jsonFenceRegex = try? NSRegularExpression(
            pattern: #"```(?:json|JSON)?\s*(\{[\s\S]*?\})\s*```"#
        ) {
            let ns = trimmed as NSString
            let matches = jsonFenceRegex.matches(in: trimmed, range: NSRange(location: 0, length: ns.length))
            if let match = matches.last(where: { m in
                let snippet = ns.substring(with: m.range(at: 1))
                return snippet.contains("schemaVersion") || snippet.contains("gameChanges")
            }) ?? matches.first {
                return ns.substring(with: match.range(at: 1)).trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }

        // Fall back to outermost { ... } span.
        if let start = trimmed.firstIndex(of: "{"), let end = trimmed.lastIndex(of: "}"), start < end {
            return String(trimmed[start...end])
        }
        return trimmed
    }

    public nonisolated static func parseAndPreview(
        rawInput: String,
        games: [GameEntry],
        fallbackGameID: UUID? = nil,
        sourceLabel: String = "Manual Paste"
    ) throws -> AIFixPatchPreview {
        let extracted = extractJSONPayload(from: rawInput)
        guard let data = extracted.data(using: .utf8),
              let rawObject = try? JSONSerialization.jsonObject(with: data, options: []),
              var dict = rawObject as? [String: Any] else {
            throw AIFixPatchError.unparseableJSONObject
        }

        guard let schemaVersion = dict["schemaVersion"] as? Int else {
            throw AIFixPatchError.missingSchemaVersion
        }
        guard schemaVersion == 1 else {
            throw AIFixPatchError.unsupportedSchemaVersion(schemaVersion)
        }

        var rejected: [String] = []
        var warnings: [String] = []

        // Audit & strip unknown/dangerous top-level keys.
        for key in dict.keys.sorted() where !allowedTopLevelKeys.contains(key) {
            rejected.append(key)
            dict.removeValue(forKey: key)
        }

        // Audit & sanitize gameChanges.
        if var gc = dict["gameChanges"] as? [String: Any] {
            for key in gc.keys.sorted() where !allowedGameChangeKeys.contains(key) {
                rejected.append("gameChanges.\(key)")
                gc.removeValue(forKey: key)
            }

            // Normalize friendly string/int values for EnhancementMode / EnhancementLimit.
            if let modeStr = gc["enhancementMode"] as? String {
                switch modeStr.lowercased() {
                case "original", "off", "0": gc["enhancementMode"] = EnhancementMode.original.rawValue
                case "automatic", "auto", "1": gc["enhancementMode"] = EnhancementMode.automatic.rawValue
                case "pixel", "nearest", "2": gc["enhancementMode"] = EnhancementMode.pixel.rawValue
                default:
                    rejected.append("gameChanges.enhancementMode(\(modeStr))")
                    gc.removeValue(forKey: "enhancementMode")
                }
            }
            if let limitStr = gc["enhancementLimit"] as? String {
                switch limitStr.lowercased() {
                case "window", "auto", "0": gc["enhancementLimit"] = EnhancementLimit.window.rawValue
                case "compact", "1280": gc["enhancementLimit"] = EnhancementLimit.compact.rawValue
                case "medium", "1920": gc["enhancementLimit"] = EnhancementLimit.medium.rawValue
                case "large", "2560": gc["enhancementLimit"] = EnhancementLimit.large.rawValue
                default:
                    rejected.append("gameChanges.enhancementLimit(\(limitStr))")
                    gc.removeValue(forKey: "enhancementLimit")
                }
            }

            sanitizeSubObject(&gc, key: "webRuntime", allowed: allowedWebRuntimeKeys, rejected: &rejected)
            sanitizeSubObject(&gc, key: "easyRPG", allowed: allowedEasyRPGKeys, rejected: &rejected)
            sanitizeSubObject(&gc, key: "mkxpZ", allowed: allowedMkxpZKeys, rejected: &rejected)
            sanitizeSubObject(&gc, key: "kirikiriSDL2", allowed: allowedKirikiriKeys, rejected: &rejected)
            sanitizeSubObject(&gc, key: "onscripter", allowed: allowedONScripterKeys, rejected: &rejected)
            sanitizeSubObject(&gc, key: "ruffle", allowed: allowedRuffleKeys, rejected: &rejected)
            sanitizeSubObject(&gc, key: "renpy", allowed: allowedRenpyKeys, rejected: &rejected)
            sanitizeSubObject(&gc, key: "nwjs", allowed: allowedNWJSKeys, rejected: &rejected)

            if let rawEnv = gc["customEnvironment"] as? [String: Any] {
                var stringEnv: [String: String] = [:]
                for (k, v) in rawEnv {
                    if let s = v as? String {
                        stringEnv[k] = s
                    } else {
                        rejected.append("gameChanges.customEnvironment.\(k)")
                    }
                }
                let sanitized = GameLaunchConfigResolver.sanitizedCustomEnvironment(stringEnv)
                for k in stringEnv.keys.sorted() where sanitized[k.trimmingCharacters(in: .whitespacesAndNewlines)] == nil {
                    rejected.append("gameChanges.customEnvironment.\(k)")
                }
                gc["customEnvironment"] = sanitized
            }

            dict["gameChanges"] = gc
        } else if dict["gameChanges"] != nil {
            rejected.append("gameChanges")
            dict.removeValue(forKey: "gameChanges")
        }

        let cleanData = try JSONSerialization.data(withJSONObject: dict, options: [])
        let doc: AIFixPatchDocument
        do {
            doc = try JSONDecoder().decode(AIFixPatchDocument.self, from: cleanData)
        } catch {
            throw AIFixPatchError.invalidJSON(error.localizedDescription)
        }

        // Resolve target game.
        let target: GameEntry? = {
            if let idStr = doc.targetGameID, let uuid = UUID(uuidString: idStr),
               let found = games.first(where: { $0.id == uuid }) {
                return found
            }
            if let title = doc.targetGameTitle?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty {
                let lower = title.lowercased()
                if let found = games.first(where: {
                    $0.title.lowercased() == lower || $0.displayTitle.lowercased() == lower
                }) {
                    return found
                }
            }
            if let fallbackGameID, let found = games.first(where: { $0.id == fallbackGameID }) {
                return found
            }
            return nil
        }()

        guard let targetGame = target else {
            let desc = doc.targetGameID ?? doc.targetGameTitle ?? "none"
            throw AIFixPatchError.targetGameNotFound(desc)
        }

        let diffs = computeDiffs(game: targetGame, changes: doc.gameChanges)
        if !rejected.isEmpty {
            warnings.append("Ignored unsafe or unknown fields: \(rejected.joined(separator: ", "))")
        }
        if diffs.isEmpty {
            warnings.append("Patch contains no effective changes compared to current settings.")
        }

        return AIFixPatchPreview(
            document: doc,
            targetGameID: targetGame.id,
            targetGameTitle: targetGame.displayTitle,
            diffs: diffs,
            rejectedFields: rejected,
            warnings: warnings,
            sourceLabel: sourceLabel
        )
    }

    public nonisolated static func apply(preview: AIFixPatchPreview, to game: GameEntry) -> GameEntry {
        guard let c = preview.document.gameChanges else { return game }
        var updated = game

        if let backend = c.preferredBackend {
            updated.preferredBackend = backend
        }
        if let locale = c.wineLocale {
            updated.localePreset = locale
        }
        if let encoding = c.textEncoding {
            updated.encodingPreference = encoding
        }
        if let mode = c.enhancementMode {
            updated.enhancementModeOverride = mode
        }
        if let limit = c.enhancementLimit {
            updated.enhancementLimitOverride = limit
        }

        if c.wineGraphicsBackend != nil || c.winePrefixMode != nil || c.wineWindowsVersion != nil
            || c.wineEnableESync != nil || c.wineEnableRetinaMode != nil
            || c.wineMouseWarpOverride != nil || c.dxmtMetalFXMode != nil {
            var wc = updated.wineConfig ?? WineGameConfig()
            if let v = c.wineGraphicsBackend { wc.graphicsBackend = v }
            if let v = c.winePrefixMode { wc.prefixMode = v }
            if let v = c.wineWindowsVersion { wc.windowsVersion = v }
            if let v = c.wineEnableESync { wc.enableESync = v }
            if let v = c.wineEnableRetinaMode { wc.enableRetinaMode = v }
            if let v = c.wineMouseWarpOverride { wc.mouseWarpOverride = v }
            if let v = c.dxmtMetalFXMode { wc.dxmtMetalFXSwapchain = v }
            updated.wineConfig = wc
        }

        if c.easyRPG != nil || c.mkxpZ != nil || c.kirikiriSDL2 != nil || c.onscripter != nil
            || c.ruffle != nil || c.renpy != nil || c.nwjs != nil || c.webRuntime != nil {
            var ov = updated.engineOverrides ?? EngineLaunchOverrides()
            if let w = c.webRuntime {
                var cur = ov.webRuntime ?? WebRuntimeOverrides()
                if let v = w.enableMissingImageGuard { cur.enableMissingImageGuard = v }
                if let v = w.enableAudioSiblingFallback { cur.enableAudioSiblingFallback = v }
                ov.webRuntime = cur
            }
            if let e = c.easyRPG {
                var cur = ov.easyRPG ?? EasyRPGOverrides()
                if let v = e.pauseOnFocusLost { cur.pauseOnFocusLost = v }
                if let v = e.vsync { cur.vsync = v }
                if let v = e.fpsLimit { cur.fpsLimit = min(240, max(15, v)) }
                if let v = e.disableAudio { cur.disableAudio = v }
                if let v = e.disableRTP { cur.disableRTP = v }
                ov.easyRPG = cur
            }
            if let m = c.mkxpZ {
                var cur = ov.mkxpZ ?? MkxpZOverrides()
                if let v = m.smoothScaling { cur.smoothScaling = v }
                if let v = m.vsync { cur.vsync = v }
                if let v = m.fixedAspectRatio { cur.fixedAspectRatio = v }
                if let v = m.frameSkip { cur.frameSkip = v }
                if let v = m.solidFonts { cur.solidFonts = v }
                ov.mkxpZ = cur
            }
            if let k = c.kirikiriSDL2 {
                var cur = ov.kirikiriSDL2 ?? KirikiriSDL2Overrides()
                if let v = k.renderer { cur.renderer = v }
                if let v = k.highDPI { cur.highDPI = v }
                ov.kirikiriSDL2 = cur
            }
            if let o = c.onscripter {
                var cur = ov.onscripter ?? ONScripterOverrides()
                if let v = o.renderFontOutline { cur.renderFontOutline = v }
                if let v = o.wheelDownAdvance { cur.wheelDownAdvance = v }
                if let v = o.disableVideo { cur.disableVideo = v }
                ov.onscripter = cur
            }
            if let r = c.ruffle {
                var cur = ov.ruffle ?? RuffleOverrides()
                if let v = r.quality { cur.quality = v }
                if let v = r.scaleMode { cur.scaleMode = v }
                if let v = r.powerPreference { cur.powerPreference = v }
                ov.ruffle = cur
            }
            if let r = c.renpy {
                var cur = ov.renpy ?? RenpyOverrides()
                if let v = r.renderer { cur.renderer = v }
                if let v = r.glVSync { cur.glVSync = v }
                if let v = r.performanceTest { cur.performanceTest = v }
                ov.renpy = cur
            }
            if let n = c.nwjs {
                var cur = ov.nwjs ?? NWJSOverrides()
                if let v = n.disableGPU { cur.disableGPU = v }
                if let v = n.isolateUserDataDir { cur.isolateUserDataDir = v }
                if let v = n.ignoreGPUBlocklist { cur.ignoreGPUBlocklist = v }
                ov.nwjs = cur
            }
            updated.engineOverrides = ov
        }

        if let rawEnv = c.customEnvironment {
            var merged = GameLaunchConfigResolver.sanitizedCustomEnvironment(updated.customEnvironment)
            let incoming = GameLaunchConfigResolver.sanitizedCustomEnvironment(rawEnv)
            for (k, v) in incoming {
                merged[k] = v
            }
            updated.customEnvironment = merged.isEmpty ? nil : merged
        }

        return updated
    }

    public nonisolated static func overrideSchemaJSON() -> String {
        let schema: [String: Any] = [
            "schemaVersion": 1,
            "description": "Playfolio safe whitelist patch format (playfolio-fix.json). Unsafe keys are stripped and reported.",
            "topLevelFields": [
                "schemaVersion": "Int (required, must be 1)",
                "targetGameID": "UUID string (optional)",
                "targetGameTitle": "String (optional fallback matcher)",
                "summary": "String (optional)",
                "rationale": "String (optional)",
                "gameChanges": "Object (optional)"
            ],
            "allowedGameChanges": [
                "preferredBackend": RuntimeBackend.allCases.map(\.rawValue),
                "wineGraphicsBackend": WineGraphicsBackend.allCases.map(\.rawValue),
                "winePrefixMode": WinePrefixMode.allCases.map(\.rawValue),
                "wineWindowsVersion": WineWindowsVersion.allCases.map(\.rawValue),
                "wineLocale": LocalePreset.allCases.map(\.rawValue),
                "wineEnableESync": "Bool",
                "wineEnableRetinaMode": "Bool",
                "wineMouseWarpOverride": WineMouseWarpOverride.allCases.map(\.rawValue),
                "dxmtMetalFXMode": DXMTMetalFXSwapchainMode.allCases.map(\.rawValue),
                "textEncoding": TextEncodingPreference.allCases.map(\.rawValue),
                "enhancementMode": ["original", "automatic", "pixel"],
                "enhancementLimit": ["window", "1280", "1920", "2560"],
                "webRuntime": ["enableMissingImageGuard": "Bool", "enableAudioSiblingFallback": "Bool"],
                "easyRPG": ["pauseOnFocusLost": "Bool", "vsync": "Bool", "fpsLimit": "Int (15-240)", "disableAudio": "Bool", "disableRTP": "Bool"],
                "mkxpZ": ["smoothScaling": "Bool", "vsync": "Bool", "fixedAspectRatio": "Bool", "frameSkip": "Bool", "solidFonts": "Bool"],
                "kirikiriSDL2": ["renderer": "String (metal|opengl)", "highDPI": "Bool"],
                "onscripter": ["renderFontOutline": "Bool", "wheelDownAdvance": "Bool", "disableVideo": "Bool"],
                "ruffle": [
                    "quality": RuffleQuality.allCases.map(\.rawValue),
                    "scaleMode": RuffleScaleMode.allCases.map(\.rawValue),
                    "powerPreference": RufflePowerPreference.allCases.map(\.rawValue)
                ],
                "renpy": ["renderer": RenpyRenderer.allCases.map(\.rawValue), "glVSync": "Bool", "performanceTest": "Bool"],
                "nwjs": ["disableGPU": "Bool", "isolateUserDataDir": "Bool", "ignoreGPUBlocklist": "Bool"],
                "customEnvironment": "Dictionary<String, String> (blocked: DYLD_INSERT_LIBRARIES, DYLD_LIBRARY_PATH, LD_PRELOAD, HAKU_SESSION_ID, HAKU_SESSION_SHM)"
            ],
            "forbiddenFields": [
                "dllOverrides", "customArguments", "executablePath", "customUserScript", "shell", "command", "script"
            ]
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: schema, options: [.prettyPrinted, .sortedKeys]) else {
            return "{}"
        }
        return String(decoding: data, as: UTF8.self)
    }

    // MARK: - Internal Helpers

    private nonisolated static func sanitizeSubObject(
        _ gc: inout [String: Any],
        key: String,
        allowed: Set<String>,
        rejected: inout [String]
    ) {
        guard let raw = gc[key] else { return }
        guard var sub = raw as? [String: Any] else {
            rejected.append("gameChanges.\(key)")
            gc.removeValue(forKey: key)
            return
        }
        for subKey in sub.keys.sorted() where !allowed.contains(subKey) {
            rejected.append("gameChanges.\(key).\(subKey)")
            sub.removeValue(forKey: subKey)
        }
        gc[key] = sub
    }

    private nonisolated static func fmtOptBool(_ value: Bool?) -> String {
        guard let value else { return "inherit" }
        return value ? "true" : "false"
    }

    private nonisolated static func computeDiffs(game: GameEntry, changes: AIFixGameChanges?) -> [AIFixFieldDiff] {
        guard let c = changes else { return [] }
        var diffs: [AIFixFieldDiff] = []
        func add(_ key: String, _ zh: String, _ en: String, _ before: String, _ after: String) {
            if before != after {
                diffs.append(AIFixFieldDiff(fieldKey: key, labelZh: zh, labelEn: en, beforeValue: before, afterValue: after))
            }
        }

        if let v = c.preferredBackend {
            add("preferredBackend", "运行后端", "Runtime Backend", game.preferredBackend.rawValue, v.rawValue)
        }
        if let v = c.wineLocale {
            add("wineLocale", "区域设置", "Locale Preset", game.localePreset.rawValue, v.rawValue)
        }
        if let v = c.textEncoding {
            add("textEncoding", "文本编码", "Text Encoding", game.encodingPreference.rawValue, v.rawValue)
        }
        if let v = c.enhancementMode {
            let before = game.enhancementModeOverride.map { "\($0)" } ?? "inherit"
            add("enhancementMode", "画面增强模式", "Enhancement Mode", before, "\(v)")
        }
        if let v = c.enhancementLimit {
            let before = game.enhancementLimitOverride.map { "\($0.rawValue)" } ?? "inherit"
            add("enhancementLimit", "处理分辨率上限", "Processing Limit", before, "\(v.rawValue)")
        }

        let wc = game.wineConfig ?? WineGameConfig()
        if let v = c.wineGraphicsBackend {
            add("wineGraphicsBackend", "Wine 图形后端", "Wine Graphics Backend", wc.graphicsBackend.rawValue, v.rawValue)
        }
        if let v = c.winePrefixMode {
            add("winePrefixMode", "Wine 容器模式", "Wine Prefix Mode", wc.prefixMode.rawValue, v.rawValue)
        }
        if let v = c.wineWindowsVersion {
            add("wineWindowsVersion", "Windows 版本", "Windows Version", wc.windowsVersion.rawValue, v.rawValue)
        }
        if let v = c.wineEnableESync {
            add("wineEnableESync", "Wine ESync", "Wine ESync", "\(wc.enableESync)", "\(v)")
        }
        if let v = c.wineEnableRetinaMode {
            add("wineEnableRetinaMode", "Wine Retina 模式", "Wine Retina Mode", "\(wc.enableRetinaMode)", "\(v)")
        }
        if let v = c.wineMouseWarpOverride {
            add("wineMouseWarpOverride", "指针回中 (MouseWarp)", "MouseWarpOverride", wc.mouseWarpOverride.rawValue, v.rawValue)
        }
        if let v = c.dxmtMetalFXMode {
            add("dxmtMetalFXMode", "DXMT MetalFX 交换链", "DXMT MetalFX", wc.dxmtMetalFXSwapchain.rawValue, v.rawValue)
        }

        let ov = game.engineOverrides ?? EngineLaunchOverrides()
        if let w = c.webRuntime {
            let cur = ov.webRuntime ?? WebRuntimeOverrides()
            if let v = w.enableMissingImageGuard {
                add("webRuntime.enableMissingImageGuard", "缺失图片守卫", "Missing Image Guard", fmtOptBool(cur.enableMissingImageGuard), "\(v)")
            }
            if let v = w.enableAudioSiblingFallback {
                add("webRuntime.enableAudioSiblingFallback", "音频兄弟回退", "Audio Sibling Fallback", fmtOptBool(cur.enableAudioSiblingFallback), "\(v)")
            }
        }
        if let e = c.easyRPG {
            let cur = ov.easyRPG ?? EasyRPGOverrides()
            if let v = e.pauseOnFocusLost { add("easyRPG.pauseOnFocusLost", "失焦暂停", "EasyRPG Pause on Focus Lost", fmtOptBool(cur.pauseOnFocusLost), "\(v)") }
            if let v = e.vsync { add("easyRPG.vsync", "EasyRPG VSync", "EasyRPG VSync", fmtOptBool(cur.vsync), "\(v)") }
            if let v = e.fpsLimit { add("easyRPG.fpsLimit", "EasyRPG 帧率上限", "EasyRPG FPS Limit", cur.fpsLimit.map(String.init) ?? "inherit", "\(min(240, max(15, v)))") }
            if let v = e.disableAudio { add("easyRPG.disableAudio", "EasyRPG 静音排障", "EasyRPG Disable Audio", fmtOptBool(cur.disableAudio), "\(v)") }
            if let v = e.disableRTP { add("easyRPG.disableRTP", "EasyRPG 禁用 RTP", "EasyRPG Disable RTP", fmtOptBool(cur.disableRTP), "\(v)") }
        }
        if let m = c.mkxpZ {
            let cur = ov.mkxpZ ?? MkxpZOverrides()
            if let v = m.smoothScaling { add("mkxpZ.smoothScaling", "mkxp-z 平滑缩放", "mkxp-z Smooth Scaling", fmtOptBool(cur.smoothScaling), "\(v)") }
            if let v = m.vsync { add("mkxpZ.vsync", "mkxp-z VSync", "mkxp-z VSync", fmtOptBool(cur.vsync), "\(v)") }
            if let v = m.fixedAspectRatio { add("mkxpZ.fixedAspectRatio", "mkxp-z 固定比例", "mkxp-z Fixed Aspect", fmtOptBool(cur.fixedAspectRatio), "\(v)") }
            if let v = m.frameSkip { add("mkxpZ.frameSkip", "mkxp-z 允许跳帧", "mkxp-z Frame Skip", fmtOptBool(cur.frameSkip), "\(v)") }
            if let v = m.solidFonts { add("mkxpZ.solidFonts", "mkxp-z 实心字体", "mkxp-z Solid Fonts", fmtOptBool(cur.solidFonts), "\(v)") }
        }
        if let k = c.kirikiriSDL2 {
            let cur = ov.kirikiriSDL2 ?? KirikiriSDL2Overrides()
            if let v = k.renderer { add("kirikiriSDL2.renderer", "Kirikiri SDL 渲染器", "Kirikiri SDL Renderer", cur.renderer ?? "inherit", v) }
            if let v = k.highDPI { add("kirikiriSDL2.highDPI", "Kirikiri HiDPI", "Kirikiri HiDPI", fmtOptBool(cur.highDPI), "\(v)") }
        }
        if let o = c.onscripter {
            let cur = ov.onscripter ?? ONScripterOverrides()
            if let v = o.renderFontOutline { add("onscripter.renderFontOutline", "ONScripter 字体描边", "ONScripter Font Outline", fmtOptBool(cur.renderFontOutline), "\(v)") }
            if let v = o.wheelDownAdvance { add("onscripter.wheelDownAdvance", "ONScripter 滚轮翻页", "ONScripter Wheel Advance", fmtOptBool(cur.wheelDownAdvance), "\(v)") }
            if let v = o.disableVideo { add("onscripter.disableVideo", "ONScripter 禁用视频", "ONScripter Disable Video", fmtOptBool(cur.disableVideo), "\(v)") }
        }
        if let r = c.ruffle {
            let cur = ov.ruffle ?? RuffleOverrides()
            if let v = r.quality { add("ruffle.quality", "Ruffle 品质", "Ruffle Quality", cur.quality?.rawValue ?? "inherit", v.rawValue) }
            if let v = r.scaleMode { add("ruffle.scaleMode", "Ruffle 缩放模式", "Ruffle Scale Mode", cur.scaleMode?.rawValue ?? "inherit", v.rawValue) }
            if let v = r.powerPreference { add("ruffle.powerPreference", "Ruffle GPU 偏好", "Ruffle Power Preference", cur.powerPreference?.rawValue ?? "inherit", v.rawValue) }
        }
        if let r = c.renpy {
            let cur = ov.renpy ?? RenpyOverrides()
            if let v = r.renderer { add("renpy.renderer", "Ren'Py 渲染器", "Ren'Py Renderer", cur.renderer?.rawValue ?? "inherit", v.rawValue) }
            if let v = r.glVSync { add("renpy.glVSync", "Ren'Py GL VSync", "Ren'Py GL VSync", fmtOptBool(cur.glVSync), "\(v)") }
            if let v = r.performanceTest { add("renpy.performanceTest", "Ren'Py 性能测试", "Ren'Py Perf Test", fmtOptBool(cur.performanceTest), "\(v)") }
        }
        if let n = c.nwjs {
            let cur = ov.nwjs ?? NWJSOverrides()
            if let v = n.disableGPU { add("nwjs.disableGPU", "NW.js 禁用 GPU", "NW.js Disable GPU", fmtOptBool(cur.disableGPU), "\(v)") }
            if let v = n.isolateUserDataDir { add("nwjs.isolateUserDataDir", "NW.js 独立 Profile", "NW.js Isolate Profile", fmtOptBool(cur.isolateUserDataDir), "\(v)") }
            if let v = n.ignoreGPUBlocklist { add("nwjs.ignoreGPUBlocklist", "NW.js 忽略 GPU 黑名单", "NW.js Ignore GPU Blocklist", fmtOptBool(cur.ignoreGPUBlocklist), "\(v)") }
        }
        if let env = c.customEnvironment {
            let existing = GameLaunchConfigResolver.sanitizedCustomEnvironment(game.customEnvironment)
            let incoming = GameLaunchConfigResolver.sanitizedCustomEnvironment(env)
            for key in incoming.keys.sorted() {
                let before = existing[key] ?? "(unset)"
                let after = incoming[key] ?? ""
                add("customEnvironment.\(key)", "环境变量 \(key)", "Env \(key)", before, after)
            }
        }
        return diffs
    }
}
