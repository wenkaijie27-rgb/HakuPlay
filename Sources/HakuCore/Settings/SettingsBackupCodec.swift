import Foundation

public struct HakuPlaySettingsSnapshot: Codable, Equatable, Sendable {
    public var appLanguage: AppLanguage
    public var appAppearanceMode: AppAppearanceMode?
    public var buttonHoverStyle: ButtonHoverStyle?
    public var hasCompletedOnboarding: Bool
    public var keepResidentInMenuBar: Bool
    public var confirmQuitWithRunningGames: Bool
    public var defaultGameSpeed: Double
    public var defaultGameVolume: Double
    public var defaultStartMuted: Bool
    public var autoSnapshotBeforeTrainer: Bool
    public var enhancementMode: EnhancementMode?
    public var enhancementLimit: EnhancementLimit?
    public var defaultUpscaleFactor: HDUpscaleFactor?
    public var upscaleStyle: HDUpscaleStyle?
    // Legacy decode-only compatibility keys from <= v0.8
    public var enableHDUpscaling: Bool?
    public var upscaleWindowPreset: String?
    public var autoAttachUpscalerOnLaunch: Bool?
    public var sessionBarLayout: SessionLayout?
    public var sessionPopupLayout: SessionLayout?
    public var showSessionBarFPS: Bool?
    public var showSessionBarMemory: Bool?
    public var showSessionBarCPU: Bool?
    public var showSessionBarSpeed: Bool?
    public var showSessionBarAudio: Bool?
    public var showSessionBarUpscale: Bool?
    public var showSessionBarLogs: Bool?
    public var autoCheckAppUpdates: Bool
    public var autoDownloadAppUpdates: Bool
    public var popoverWidgets: [HakuPopoverWidgetID]
    public var popoverWidgetSpans: [String: HakuPopoverWidgetSpan]
    public var popoverCustomWidth: Double
    public var popoverCustomHeight: Double
    public var pinnedMenuBarItems: [HakuMenuBarPinID]?
    public var showTelemetryInMenuBarOnlyWhenGaming: Bool?
    public var catalogSources: [GameCatalogSource]
    public var communityFeeds: [CommunityFeedSource]?
    public var runtimeDefaults: GlobalRuntimeDefaults?

    public init(
        appLanguage: AppLanguage,
        appAppearanceMode: AppAppearanceMode = .system,
        buttonHoverStyle: ButtonHoverStyle = .appleTVParallax,
        hasCompletedOnboarding: Bool,
        keepResidentInMenuBar: Bool,
        confirmQuitWithRunningGames: Bool,
        defaultGameSpeed: Double,
        defaultGameVolume: Double,
        defaultStartMuted: Bool,
        autoSnapshotBeforeTrainer: Bool,
        enhancementMode: EnhancementMode? = nil,
        enhancementLimit: EnhancementLimit? = nil,
        defaultUpscaleFactor: HDUpscaleFactor = .off1x,
        upscaleStyle: HDUpscaleStyle = .artworkAndText,
        sessionBarLayout: SessionLayout? = nil,
        sessionPopupLayout: SessionLayout? = nil,
        showSessionBarFPS: Bool? = true,
        showSessionBarMemory: Bool? = true,
        showSessionBarCPU: Bool? = false,
        showSessionBarSpeed: Bool? = true,
        showSessionBarAudio: Bool? = true,
        showSessionBarUpscale: Bool? = true,
        showSessionBarLogs: Bool? = true,
        autoCheckAppUpdates: Bool,
        autoDownloadAppUpdates: Bool,
        popoverWidgets: [HakuPopoverWidgetID],
        popoverWidgetSpans: [String: HakuPopoverWidgetSpan],
        popoverCustomWidth: Double,
        popoverCustomHeight: Double,
        pinnedMenuBarItems: [HakuMenuBarPinID]? = [],
        showTelemetryInMenuBarOnlyWhenGaming: Bool? = true,
        catalogSources: [GameCatalogSource],
        communityFeeds: [CommunityFeedSource]? = nil,
        runtimeDefaults: GlobalRuntimeDefaults? = nil
    ) {
        self.appLanguage = appLanguage
        self.appAppearanceMode = appAppearanceMode
        self.buttonHoverStyle = buttonHoverStyle
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.keepResidentInMenuBar = keepResidentInMenuBar
        self.confirmQuitWithRunningGames = confirmQuitWithRunningGames
        self.defaultGameSpeed = defaultGameSpeed
        self.defaultGameVolume = defaultGameVolume
        self.defaultStartMuted = defaultStartMuted
        self.autoSnapshotBeforeTrainer = autoSnapshotBeforeTrainer
        self.enhancementMode = enhancementMode
        self.enhancementLimit = enhancementLimit
        self.defaultUpscaleFactor = defaultUpscaleFactor
        self.upscaleStyle = upscaleStyle
        self.enableHDUpscaling = nil
        self.upscaleWindowPreset = nil
        self.autoAttachUpscalerOnLaunch = nil
        self.sessionBarLayout = sessionBarLayout
        self.sessionPopupLayout = sessionPopupLayout
        self.showSessionBarFPS = showSessionBarFPS
        self.showSessionBarMemory = showSessionBarMemory
        self.showSessionBarCPU = showSessionBarCPU
        self.showSessionBarSpeed = showSessionBarSpeed
        self.showSessionBarAudio = showSessionBarAudio
        self.showSessionBarUpscale = showSessionBarUpscale
        self.showSessionBarLogs = showSessionBarLogs
        self.autoCheckAppUpdates = autoCheckAppUpdates
        self.autoDownloadAppUpdates = autoDownloadAppUpdates
        self.popoverWidgets = popoverWidgets
        self.popoverWidgetSpans = popoverWidgetSpans
        self.popoverCustomWidth = popoverCustomWidth
        self.popoverCustomHeight = popoverCustomHeight
        self.pinnedMenuBarItems = pinnedMenuBarItems
        self.showTelemetryInMenuBarOnlyWhenGaming = showTelemetryInMenuBarOnlyWhenGaming
        self.catalogSources = catalogSources
        self.communityFeeds = communityFeeds
        self.runtimeDefaults = runtimeDefaults
    }
}

public struct TranslationBackupSnapshot: Codable, Equatable, Sendable {
    public var endpointURL: String
    public var modelName: String
    public var targetLanguage: String
    public var enableLiveFallback: Bool
    public var apiKey: String?

    public init(from settings: TranslationSettings, includeAPIKey: Bool) {
        self.endpointURL = settings.endpointURL
        self.modelName = settings.modelName
        self.targetLanguage = settings.targetLanguage
        self.enableLiveFallback = settings.enableLiveFallback
        self.apiKey = includeAPIKey && !settings.apiKey.isEmpty ? settings.apiKey : nil
    }

    public func applying(to current: TranslationSettings) -> TranslationSettings {
        var next = current
        let trimmedURL = endpointURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedURL.isEmpty { next.endpointURL = trimmedURL }
        let trimmedModel = modelName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedModel.isEmpty { next.modelName = trimmedModel }
        let trimmedTarget = targetLanguage.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedTarget.isEmpty { next.targetLanguage = trimmedTarget }
        next.enableLiveFallback = enableLiveFallback
        if let apiKey, !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            next.apiKey = apiKey
        }
        return next
    }
}

public struct GameRecipeBackup: Codable, Equatable, Sendable {
    public var gameID: UUID?
    public var title: String
    public var engine: GameEngine
    public var preferredBackend: RuntimeBackend
    public var encodingPreference: TextEncodingPreference
    public var localePreset: LocalePreset
    public var customArguments: [String]?
    public var wineConfig: WineGameConfig?
    public var defaultSpeed: Double?
    public var defaultVolume: Double?
    public var startMuted: Bool?
    public var enhancementModeOverride: EnhancementMode?
    public var enhancementLimitOverride: EnhancementLimit?
    public var engineOverrides: EngineLaunchOverrides?
    public var isFavorite: Bool

    public init(from game: GameEntry) {
        self.gameID = game.id
        self.title = game.title
        self.engine = game.engine
        self.preferredBackend = game.preferredBackend
        self.encodingPreference = game.encodingPreference
        self.localePreset = game.localePreset
        self.customArguments = game.customArguments.isEmpty ? nil : game.customArguments
        self.wineConfig = game.wineConfig
        self.defaultSpeed = game.defaultSpeed
        self.defaultVolume = game.defaultVolume
        self.startMuted = game.startMuted
        self.enhancementModeOverride = game.enhancementModeOverride
        self.enhancementLimitOverride = game.enhancementLimitOverride
        self.engineOverrides = game.engineOverrides
        self.isFavorite = game.isFavorite
    }

    public func apply(to game: inout GameEntry) {
        game.preferredBackend = preferredBackend
        game.encodingPreference = encodingPreference
        game.localePreset = localePreset
        if let customArguments {
            game.customArguments = customArguments
        }
        game.wineConfig = wineConfig
        game.defaultSpeed = defaultSpeed
        game.defaultVolume = defaultVolume
        game.startMuted = startMuted
        game.enhancementModeOverride = enhancementModeOverride
        game.enhancementLimitOverride = enhancementLimitOverride
        game.engineOverrides = engineOverrides
        game.isFavorite = isFavorite
    }
}

public struct HakuPlayBackupEnvelope: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var appEdition: String
    public var appVersion: String
    public var exportedAt: Date
    public var settings: HakuPlaySettingsSnapshot
    public var translation: TranslationBackupSnapshot?
    public var gameRecipes: [GameRecipeBackup]?

    public init(
        schemaVersion: Int = Self.currentSchemaVersion,
        appEdition: String,
        appVersion: String,
        exportedAt: Date = Date(),
        settings: HakuPlaySettingsSnapshot,
        translation: TranslationBackupSnapshot? = nil,
        gameRecipes: [GameRecipeBackup]? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.appEdition = appEdition
        self.appVersion = appVersion
        self.exportedAt = exportedAt
        self.settings = settings
        self.translation = translation
        self.gameRecipes = gameRecipes
    }
}

public struct SettingsBackupImportResult: Equatable, Sendable {
    public let restoredSettingCount: Int
    public let restoredTranslationSettings: Bool
    public let matchedGameRecipeCount: Int
    public let sourceEdition: String
    public let sourceVersion: String

    public func summaryText(lang: AppLanguage) -> String {
        var parts = [
            L10n.t(
                "已恢复 \(restoredSettingCount) 项配置（来自 \(sourceEdition) v\(sourceVersion)）",
                "Restored \(restoredSettingCount) settings (from \(sourceEdition) v\(sourceVersion))",
                lang
            )
        ]
        if restoredTranslationSettings {
            parts.append(L10n.t("AI 翻译配置", "Translation config", lang))
        }
        if matchedGameRecipeCount > 0 {
            parts.append(L10n.t("同步 \(matchedGameRecipeCount) 款游戏兼容配置", "applied \(matchedGameRecipeCount) game recipe(s)", lang))
        }
        return parts.joined(separator: " · ")
    }
}

public enum SettingsBackupError: LocalizedError, Sendable {
    case unsupportedSchema(Int)
    case corruptedFile(String)

    public var errorDescription: String? {
        switch self {
        case .unsupportedSchema(let ver):
            return "Unsupported backup format version (schema v\(ver)). Please update \(PlayfolioBrand.name) and try again."
        case .corruptedFile(let detail):
            return "Unable to parse settings backup file: \(detail)"
        }
    }
}

public enum SettingsBackupCodec {
    public static func encodeBackup(envelope: HakuPlayBackupEnvelope) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(envelope)
    }

    public static func decodeBackup(from data: Data) throws -> HakuPlayBackupEnvelope {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let envelope: HakuPlayBackupEnvelope
        do {
            envelope = try decoder.decode(HakuPlayBackupEnvelope.self, from: data)
        } catch {
            throw SettingsBackupError.corruptedFile(error.localizedDescription)
        }
        guard envelope.schemaVersion >= 1, envelope.schemaVersion <= HakuPlayBackupEnvelope.currentSchemaVersion else {
            throw SettingsBackupError.unsupportedSchema(envelope.schemaVersion)
        }
        return envelope
    }
}

extension AppSettings {
    public func makeSnapshot() -> HakuPlaySettingsSnapshot {
        HakuPlaySettingsSnapshot(
            appLanguage: appLanguage,
            appAppearanceMode: appAppearanceMode,
            buttonHoverStyle: buttonHoverStyle,
            hasCompletedOnboarding: hasCompletedOnboarding,
            keepResidentInMenuBar: keepResidentInMenuBar,
            confirmQuitWithRunningGames: confirmQuitWithRunningGames,
            defaultGameSpeed: defaultGameSpeed,
            defaultGameVolume: defaultGameVolume,
            defaultStartMuted: defaultStartMuted,
            autoSnapshotBeforeTrainer: autoSnapshotBeforeTrainer,
            enhancementMode: enhancementMode,
            enhancementLimit: enhancementLimit,
            defaultUpscaleFactor: defaultUpscaleFactor,
            upscaleStyle: upscaleStyle,
            sessionBarLayout: sessionBarLayout,
            sessionPopupLayout: sessionPopupLayout,
            showSessionBarFPS: showSessionBarFPS,
            showSessionBarMemory: showSessionBarMemory,
            showSessionBarCPU: showSessionBarCPU,
            showSessionBarSpeed: showSessionBarSpeed,
            showSessionBarAudio: showSessionBarAudio,
            showSessionBarUpscale: showSessionBarUpscale,
            showSessionBarLogs: showSessionBarLogs,
            autoCheckAppUpdates: autoCheckAppUpdates,
            autoDownloadAppUpdates: autoDownloadAppUpdates,
            popoverWidgets: popoverWidgets,
            popoverWidgetSpans: popoverWidgetSpans,
            popoverCustomWidth: popoverCustomWidth,
            popoverCustomHeight: popoverCustomHeight,
            pinnedMenuBarItems: pinnedMenuBarItems,
            showTelemetryInMenuBarOnlyWhenGaming: showTelemetryInMenuBarOnlyWhenGaming,
            catalogSources: catalogSources,
            communityFeeds: communityFeeds.isEmpty ? nil : communityFeeds,
            runtimeDefaults: runtimeDefaults
        )
    }

    public func applySnapshot(_ snapshot: HakuPlaySettingsSnapshot) {
        appLanguage = snapshot.appLanguage
        if let mode = snapshot.appAppearanceMode {
            appAppearanceMode = mode
        }
        if let hover = snapshot.buttonHoverStyle {
            buttonHoverStyle = hover
        }
        hasCompletedOnboarding = snapshot.hasCompletedOnboarding
        keepResidentInMenuBar = snapshot.keepResidentInMenuBar
        confirmQuitWithRunningGames = snapshot.confirmQuitWithRunningGames
        defaultGameSpeed = snapshot.defaultGameSpeed
        defaultGameVolume = snapshot.defaultGameVolume
        defaultStartMuted = snapshot.defaultStartMuted
        autoSnapshotBeforeTrainer = snapshot.autoSnapshotBeforeTrainer
        if let factor = snapshot.defaultUpscaleFactor {
            defaultUpscaleFactor = factor
            enhancementMode = snapshot.enhancementMode
        }
        if let limit = snapshot.enhancementLimit { enhancementLimit = limit }
        if let style = snapshot.upscaleStyle {
            upscaleStyle = style
        }
        sessionBarLayout = snapshot.sessionBarLayout
        sessionPopupLayout = snapshot.sessionPopupLayout
        if let v = snapshot.showSessionBarFPS { showSessionBarFPS = v }
        if let v = snapshot.showSessionBarMemory { showSessionBarMemory = v }
        if let v = snapshot.showSessionBarCPU { showSessionBarCPU = v }
        if let v = snapshot.showSessionBarSpeed { showSessionBarSpeed = v }
        if let v = snapshot.showSessionBarAudio { showSessionBarAudio = v }
        if let v = snapshot.showSessionBarUpscale { showSessionBarUpscale = v }
        if let v = snapshot.showSessionBarLogs { showSessionBarLogs = v }
        autoCheckAppUpdates = snapshot.autoCheckAppUpdates
        autoDownloadAppUpdates = snapshot.autoDownloadAppUpdates
        if !snapshot.popoverWidgets.isEmpty {
            popoverWidgets = snapshot.popoverWidgets
        }
        popoverWidgetSpans = snapshot.popoverWidgetSpans
        popoverCustomWidth = snapshot.popoverCustomWidth
        popoverCustomHeight = snapshot.popoverCustomHeight
        if let pins = snapshot.pinnedMenuBarItems {
            pinnedMenuBarItems = pins
        }
        if let onlyWhenGaming = snapshot.showTelemetryInMenuBarOnlyWhenGaming {
            showTelemetryInMenuBarOnlyWhenGaming = onlyWhenGaming
        }
        if let incomingCommunityFeeds = snapshot.communityFeeds {
            communityFeeds = incomingCommunityFeeds
        }
        if let incomingRuntimeDefaults = snapshot.runtimeDefaults {
            runtimeDefaults = incomingRuntimeDefaults
        }
        applyCatalogSources(snapshot.catalogSources)
    }

    public func exportBackupData(
        edition: String,
        appVersion: String,
        translationSettings: TranslationSettings?,
        includeAPIKey: Bool = false,
        games: [GameEntry] = []
    ) throws -> Data {
        let recipes = games.isEmpty ? nil : games.map(GameRecipeBackup.init(from:))
        let envelope = HakuPlayBackupEnvelope(
            appEdition: edition,
            appVersion: appVersion,
            settings: makeSnapshot(),
            translation: translationSettings.map { TranslationBackupSnapshot(from: $0, includeAPIKey: includeAPIKey) },
            gameRecipes: recipes
        )
        return try SettingsBackupCodec.encodeBackup(envelope: envelope)
    }

    public func importBackupData(
        _ data: Data,
        translationSettings: inout TranslationSettings,
        existingGames: [GameEntry] = []
    ) throws -> (result: SettingsBackupImportResult, updatedGames: [GameEntry]) {
        let envelope = try SettingsBackupCodec.decodeBackup(from: data)
        applySnapshot(envelope.settings)

        var restoredTranslation = false
        if let incomingTranslation = envelope.translation {
            translationSettings = incomingTranslation.applying(to: translationSettings)
            restoredTranslation = true
        }

        var updatedGames: [GameEntry] = []
        if let recipes = envelope.gameRecipes, !recipes.isEmpty, !existingGames.isEmpty {
            var byID: [UUID: GameRecipeBackup] = [:]
            for recipe in recipes {
                if let gid = recipe.gameID {
                    byID[gid] = recipe
                }
            }

            // Pass 1: exact UUID match
            var matchedGameIDs: Set<UUID> = []
            var matchedRecipeIDs: Set<UUID> = []
            for var game in existingGames {
                if let exactMatch = byID[game.id] {
                    exactMatch.apply(to: &game)
                    updatedGames.append(game)
                    matchedGameIDs.insert(game.id)
                    matchedRecipeIDs.insert(game.id)
                }
            }

            // Pass 2: cross-Mac / legacy fallback only when engine+title is unambiguous on both unmatched sides
            let unmatchedRecipes = recipes.filter { recipe in
                guard let gid = recipe.gameID else { return true }
                return !matchedRecipeIDs.contains(gid)
            }
            let unmatchedGames = existingGames.filter { !matchedGameIDs.contains($0.id) }
            var recipeTitleCounts: [String: Int] = [:]
            var uniqueRecipeByTitle: [String: GameRecipeBackup] = [:]
            for recipe in unmatchedRecipes {
                let key = "\(recipe.engine.rawValue)::\(recipe.title.lowercased())"
                recipeTitleCounts[key, default: 0] += 1
                uniqueRecipeByTitle[key] = recipe
            }
            var gameTitleCounts: [String: Int] = [:]
            for game in unmatchedGames {
                let key = "\(game.engine.rawValue)::\(game.title.lowercased())"
                gameTitleCounts[key, default: 0] += 1
            }

            for var game in unmatchedGames {
                let key = "\(game.engine.rawValue)::\(game.title.lowercased())"
                if recipeTitleCounts[key] == 1, gameTitleCounts[key] == 1, let titleMatch = uniqueRecipeByTitle[key] {
                    titleMatch.apply(to: &game)
                    updatedGames.append(game)
                }
            }
        }

        let summary = SettingsBackupImportResult(
            restoredSettingCount: 27,
            restoredTranslationSettings: restoredTranslation,
            matchedGameRecipeCount: updatedGames.count,
            sourceEdition: envelope.appEdition,
            sourceVersion: envelope.appVersion
        )
        return (summary, updatedGames)
    }
}
