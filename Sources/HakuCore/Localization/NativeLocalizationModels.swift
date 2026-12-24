import Foundation

public enum LocalizationAdapterKind: String, Codable, Sendable, Hashable, CaseIterable {
    case rpgMakerMVMZ
    case rpgMakerRGSS
    case easyRPG
    case kirikiri
    case renpy
    case tyranoScript
    case onscripter
    case html5JSON
    case unsupported

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .rpgMakerMVMZ: L10n.t("RPG Maker MV / MZ (JSON + 事件脚本)", "RPG Maker MV / MZ (JSON & Events)", lang)
        case .rpgMakerRGSS: L10n.t("RPG Maker XP / VX / Ace (RGSS Ruby Marshal)", "RPG Maker XP / VX / Ace (RGSS Ruby Marshal)", lang)
        case .easyRPG: L10n.t("RPG Maker 2000 / 2003 (EasyRPG .po)", "RPG Maker 2000 / 2003 (EasyRPG .po)", lang)
        case .kirikiri: L10n.t("KiriKiri2 / KiriKiriZ (.ks / 未加密 .xp3)", "KiriKiri2 / KiriKiriZ (.ks / Unencrypted .xp3)", lang)
        case .renpy: L10n.t("Ren'Py (.rpy 脚本)", "Ren'Py (.rpy Scripts)", lang)
        case .tyranoScript: L10n.t("TyranoScript (.ks 剧本)", "TyranoScript (.ks Scenarios)", lang)
        case .onscripter: L10n.t("ONScripter (0.txt / nscript.txt)", "ONScripter (0.txt / nscript.txt)", lang)
        case .html5JSON: L10n.t("HTML5 / 通用 JSON 语言包", "HTML5 / Generic JSON Locales", lang)
        case .unsupported: L10n.t("暂不支持无损解包", "Not Yet Supported", lang)
        }
    }
}

public struct LocalizationSupportReport: Sendable, Equatable {
    public let adapter: LocalizationAdapterKind
    public let isSupported: Bool
    public let detectedFiles: [String]
    public let estimatedSegments: Int
    public let detectedControlTokens: [String]
    public let warnings: [String]

    public init(
        adapter: LocalizationAdapterKind,
        isSupported: Bool,
        detectedFiles: [String],
        estimatedSegments: Int,
        detectedControlTokens: [String],
        warnings: [String]
    ) {
        self.adapter = adapter
        self.isSupported = isSupported
        self.detectedFiles = detectedFiles
        self.estimatedSegments = estimatedSegments
        self.detectedControlTokens = detectedControlTokens
        self.warnings = warnings
    }
}

public struct LocalizationGlossaryEntry: Codable, Sendable, Hashable, Identifiable {
    public let id: String
    public let source: String
    public let category: String
    public var target: String

    public init(id: String, source: String, category: String, target: String = "") {
        self.id = id
        self.source = source
        self.category = category
        self.target = target
    }
}

public enum LocalizationSegmentLocator: Codable, Sendable, Hashable {
    /// Targets either a scalar string JSON leaf (when `commandIndices == nil`) or a merged RPG Maker event command list (`401`/`405`/`102`).
    case rpgMakerJSON(relativePath: String, jsonPath: [String], commandIndices: [Int]?)
    /// Targets one or more string nodes inside a Ruby Marshal `.rxdata`/`.rvdata`/`.rvdata2` file (merged `401`/`405` lines share one segment).
    case rubyMarshal(relativePath: String, nodePaths: [[Int]])
    /// Targets a GNU Gettext `.po` entry under EasyRPG's `Language/<lang>/<poFileName>`.
    case easyRPGPO(poFileName: String, msgctxt: String?, msgid: String)
    /// Targets a single line inside an unencrypted `.xp3` archive entry; applied by writing `patch.xp3` in the clone.
    case xp3EntryLineReplace(xp3ArchiveName: String, internalPath: String, lineIndex: Int, prefix: String, suffix: String)
    /// Replaces a single line inside a script file while keeping exact prefix (indent/speaker/quotes) and suffix (quotes/@/\/).
    case lineReplace(relativePath: String, lineIndex: Int, prefix: String, suffix: String)
    /// Targets a scalar string value at `keyPath` inside a JSON locale or ManualTransFile dictionary.
    case jsonKeyPath(relativePath: String, keyPath: [String])
}

public struct LocalizationSegment: Codable, Sendable, Hashable, Identifiable {
    public let id: String
    public let sectionID: String
    public let speaker: String?
    public let sourceText: String
    public let controlTokens: [String]
    public let locator: LocalizationSegmentLocator

    public init(
        id: String,
        sectionID: String,
        speaker: String? = nil,
        sourceText: String,
        controlTokens: [String] = [],
        locator: LocalizationSegmentLocator
    ) {
        self.id = id
        self.sectionID = sectionID
        self.speaker = speaker
        self.sourceText = sourceText
        self.controlTokens = controlTokens
        self.locator = locator
    }
}

public struct LocalizationSection: Codable, Sendable, Hashable, Identifiable {
    public let id: String
    public let title: String
    public let segments: [LocalizationSegment]

    public init(id: String, title: String, segments: [LocalizationSegment]) {
        self.id = id
        self.title = title
        self.segments = segments
    }
}

public struct LocalizationPackage: Codable, Sendable, Hashable {
    public let schemaVersion: Int
    public let packageID: UUID
    public let gameID: UUID
    public let gameTitle: String
    public let engine: GameEngine
    public let adapter: LocalizationAdapterKind
    public let targetLanguage: TranslationLanguageCode
    public let createdAt: Date
    public let glossary: [LocalizationGlossaryEntry]
    public let sections: [LocalizationSection]
    public let warnings: [String]

    public init(
        schemaVersion: Int = 1,
        packageID: UUID = UUID(),
        gameID: UUID,
        gameTitle: String,
        engine: GameEngine,
        adapter: LocalizationAdapterKind,
        targetLanguage: TranslationLanguageCode,
        createdAt: Date = Date(),
        glossary: [LocalizationGlossaryEntry],
        sections: [LocalizationSection],
        warnings: [String] = []
    ) {
        self.schemaVersion = schemaVersion
        self.packageID = packageID
        self.gameID = gameID
        self.gameTitle = gameTitle
        self.engine = engine
        self.adapter = adapter
        self.targetLanguage = targetLanguage
        self.createdAt = createdAt
        self.glossary = glossary
        self.sections = sections
        self.warnings = warnings
    }

    public var totalSegmentCount: Int {
        sections.reduce(0) { $0 + $1.segments.count }
    }

    public var allSegments: [LocalizationSegment] {
        sections.flatMap(\.segments)
    }

    public var allControlTokens: [String] {
        var seen: Set<String> = []
        var ordered: [String] = []
        for seg in allSegments {
            for token in seg.controlTokens where seen.insert(token).inserted {
                ordered.append(token)
            }
        }
        return ordered
    }
}

public struct LocalizationControlCodeIssue: Identifiable, Sendable, Hashable {
    public let id: String
    public let sourceText: String
    public let translatedText: String
    public let missingTokens: [String]

    public init(id: String, sourceText: String, translatedText: String, missingTokens: [String]) {
        self.id = id
        self.sourceText = sourceText
        self.translatedText = translatedText
        self.missingTokens = missingTokens
    }
}

public struct LocalizationImportValidation: Sendable, Equatable {
    public let totalSegments: Int
    public let matchedCount: Int
    public let changedCount: Int
    public let untranslatedCount: Int
    public let unknownIDs: [String]
    public let controlCodeIssues: [LocalizationControlCodeIssue]
    public let translationsByID: [String: String]

    public init(
        totalSegments: Int,
        matchedCount: Int,
        changedCount: Int,
        untranslatedCount: Int,
        unknownIDs: [String],
        controlCodeIssues: [LocalizationControlCodeIssue],
        translationsByID: [String: String]
    ) {
        self.totalSegments = totalSegments
        self.matchedCount = matchedCount
        self.changedCount = changedCount
        self.untranslatedCount = untranslatedCount
        self.unknownIDs = unknownIDs
        self.controlCodeIssues = controlCodeIssues
        self.translationsByID = translationsByID
    }
}

public struct LocalizationCloneResult: Sendable, Equatable {
    public let clonedGameURL: URL
    public let appliedSegmentsCount: Int
    public let patchedFilesCount: Int
    public let usedAPFSCoW: Bool

    public init(
        clonedGameURL: URL,
        appliedSegmentsCount: Int,
        patchedFilesCount: Int,
        usedAPFSCoW: Bool
    ) {
        self.clonedGameURL = clonedGameURL
        self.appliedSegmentsCount = appliedSegmentsCount
        self.patchedFilesCount = patchedFilesCount
        self.usedAPFSCoW = usedAPFSCoW
    }
}

public struct LocalizationMarkdownChunk: Identifiable, Sendable, Equatable {
    public let id: String
    public let index: Int
    public let total: Int
    public let suggestedFileName: String
    public let segmentCount: Int
    public let markdown: String

    public init(
        id: String,
        index: Int,
        total: Int,
        suggestedFileName: String,
        segmentCount: Int,
        markdown: String
    ) {
        self.id = id
        self.index = index
        self.total = total
        self.suggestedFileName = suggestedFileName
        self.segmentCount = segmentCount
        self.markdown = markdown
    }
}

public enum NativeLocalizationError: LocalizedError, Sendable {
    case unsupportedEngine(GameEngine)
    case encryptedArchive(engine: GameEngine, archiveName: String, detailZh: String, detailEn: String)
    case compiledBinaryEngine(engine: GameEngine, detectedTech: String)
    case noTranslatableTextFound
    case cloneFailed(String)
    case invalidSourceDirectory(String)

    public var recommendsLiveTranslator: Bool {
        switch self {
        case .encryptedArchive, .compiledBinaryEngine, .unsupportedEngine:
            return true
        case .noTranslatableTextFound, .cloneFailed, .invalidSourceDirectory:
            return false
        }
    }

    public var errorDescription: String? {
        localizedMessage(.en)
    }

    public func localizedMessage(_ lang: AppLanguage) -> String {
        switch self {
        case .unsupportedEngine(let engine):
            return L10n.t(
                "引擎「\(engine.displayName)」使用编译或专有资源格式，无法无损解包汉化。建议使用侧边实时翻译窗 (⇧⌘T)。",
                "\(engine.displayName) uses compiled or proprietary resource formats and cannot be losslessly unpacked. Please use the Live Translator (⇧⌘T).",
                lang
            )
        case .encryptedArchive(let engine, let archiveName, let detailZh, let detailEn):
            return L10n.t(
                "检测到「\(engine.displayName)」加密封包（\(archiveName)）：\(detailZh) Playfolio 不提供破解/脱壳工具，请改用侧边实时翻译窗 (⇧⌘T)。",
                "Detected encrypted \(engine.displayName) archive (\(archiveName)): \(detailEn) Playfolio does not crack encrypted packages — please use the Live Translator (⇧⌘T).",
                lang
            )
        case .compiledBinaryEngine(let engine, let detectedTech):
            return L10n.t(
                "检测到「\(detectedTech)」（\(engine.displayName)）为编译/打包型资源，无法无损提取文本并安全回导。请改用侧边实时翻译窗 (⇧⌘T)。",
                "Detected compiled/packaged \(detectedTech) (\(engine.displayName)), which cannot be safely unpacked for native patching. Please use the Live Translator (⇧⌘T).",
                lang
            )
        case .noTranslatableTextFound:
            return L10n.t("未在该游戏目录中扫描到可安全提取的明文语言包或脚本。", "No safely extractable plaintext locale or script files were found in this game folder.", lang)
        case .cloneFailed(let detail):
            return L10n.t("创建无损游戏副本失败：\(detail)", "Failed to create non-destructive game clone: \(detail)", lang)
        case .invalidSourceDirectory(let path):
            return L10n.t("源游戏目录无效或不存在：\(path)", "Source game directory not found: \(path)", lang)
        }
    }
}

public enum LocalizationControlTokenExtractor {
    private static let patternsByAdapter: [LocalizationAdapterKind: [String]] = [
        .rpgMakerMVMZ: [
            #"\\[A-Za-z]+\[\d+\]"#,
            #"\\[\.!\|<>\{\}\$\^]"#,
            #"%\d+"#
        ],
        .rpgMakerRGSS: [
            #"\\[A-Za-z]+\[\d+\]"#,
            #"\\[\.!\|<>\{\}\$\^]"#,
            #"%\d+\$[sd]|%[sd]"#
        ],
        .easyRPG: [
            #"\\[A-Za-z]+\[\d+\]"#,
            #"\\[\$\.\|!\^\\<>_]"#
        ],
        .kirikiri: [
            #"\[[A-Za-z0-9_]+(?:\s+[^\]]*)?\]"#,
            #"&[A-Za-z0-9_\.]+;"#
        ],
        .renpy: [
            #"\[[A-Za-z0-9_\.\(\)]+\]"#,
            #"\{/?[a-zA-Z0-9_=#]+\}"#,
            #"%\([A-Za-z0-9_]+\)[sdif]"#
        ],
        .tyranoScript: [
            #"\[[A-Za-z0-9_]+(?:\s+[^\]]*)?\]"#
        ],
        .onscripter: [
            #"#[0-9A-Fa-f]{6}"#,
            #"%[A-Za-z0-9_]+"#,
            #"\$[A-Za-z0-9_]+"#
        ],
        .html5JSON: [
            #"\{\{[A-Za-z0-9_\.]+\}\}"#,
            #"\{[A-Za-z0-9_]+\}"#,
            #"%\d+\$[sd]|%[sd]"#
        ],
        .unsupported: []
    ]

    public static func extractTokens(from text: String, adapter: LocalizationAdapterKind) -> [String] {
        guard let patterns = patternsByAdapter[adapter], !patterns.isEmpty else { return [] }
        let ns = text as NSString
        let fullRange = NSRange(location: 0, length: ns.length)
        var seen: Set<String> = []
        var result: [String] = []

        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            for match in regex.matches(in: text, range: fullRange) {
                let token = ns.substring(with: match.range)
                if seen.insert(token).inserted {
                    result.append(token)
                }
            }
        }
        return result
    }
}
