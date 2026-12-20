import Foundation

public enum CommunityFeedKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case mtoolDictionary
    case compatibilityRecipes

    public var id: String { rawValue }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .mtoolDictionary:
            return L10n.t("MTool 词典源 (JSON)", "MTool Dictionary (JSON)", lang)
        case .compatibilityRecipes:
            return L10n.t("兼容配方源 (JSON)", "Compatibility Recipes (JSON)", lang)
        }
    }
}

public struct CommunityFeedSource: Identifiable, Codable, Sendable, Hashable {
    public let id: UUID
    public var name: String
    public var kind: CommunityFeedKind
    public var urlString: String
    public var addedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        kind: CommunityFeedKind,
        urlString: String,
        addedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.urlString = urlString
        self.addedAt = addedAt
    }
}

/// Strictly safe subset of compatibility recipe fields accepted from community feeds.
/// Unsafe fields (DLL overrides, customArguments, env vars, executable paths, shell commands) are never decoded or applied.
public struct CommunityCompatibilityRecipe: Identifiable, Codable, Sendable, Hashable {
    public var id: String
    public var title: String
    public var engine: GameEngine
    public var recommendedBackend: RuntimeBackend
    public var encodingPreference: TextEncodingPreference?
    public var localePreset: LocalePreset?
    public var notes: String?
    public var wineGraphicsBackend: WineGraphicsBackend?
    public var wineWindowsVersion: WineWindowsVersion?
    public var wineEnableESync: Bool?
    public var wineEnableRetinaMode: Bool?
    public var wineMouseWarpOverride: WineMouseWarpOverride?
    public var enhancementMode: EnhancementMode?

    public init(
        id: String,
        title: String,
        engine: GameEngine,
        recommendedBackend: RuntimeBackend,
        encodingPreference: TextEncodingPreference? = nil,
        localePreset: LocalePreset? = nil,
        notes: String? = nil,
        wineGraphicsBackend: WineGraphicsBackend? = nil,
        wineWindowsVersion: WineWindowsVersion? = nil,
        wineEnableESync: Bool? = nil,
        wineEnableRetinaMode: Bool? = nil,
        wineMouseWarpOverride: WineMouseWarpOverride? = nil,
        enhancementMode: EnhancementMode? = nil
    ) {
        self.id = id
        self.title = title
        self.engine = engine
        self.recommendedBackend = recommendedBackend
        self.encodingPreference = encodingPreference
        self.localePreset = localePreset
        self.notes = notes
        self.wineGraphicsBackend = wineGraphicsBackend
        self.wineWindowsVersion = wineWindowsVersion
        self.wineEnableESync = wineEnableESync
        self.wineEnableRetinaMode = wineEnableRetinaMode
        self.wineMouseWarpOverride = wineMouseWarpOverride
        self.enhancementMode = enhancementMode
    }
}

public struct CommunityRecipeMatchPreview: Identifiable, Sendable, Equatable {
    public var id: UUID { gameID }
    public let gameID: UUID
    public let gameTitle: String
    public let recipe: CommunityCompatibilityRecipe
    public let proposedChanges: [String]
    public let conflictsWithExistingOverrides: [String]

    public init(
        gameID: UUID,
        gameTitle: String,
        recipe: CommunityCompatibilityRecipe,
        proposedChanges: [String],
        conflictsWithExistingOverrides: [String]
    ) {
        self.gameID = gameID
        self.gameTitle = gameTitle
        self.recipe = recipe
        self.proposedChanges = proposedChanges
        self.conflictsWithExistingOverrides = conflictsWithExistingOverrides
    }
}

public struct CommunityRecipeFeedPreview: Sendable, Equatable {
    public let feedName: String
    public let totalRecipes: Int
    public let matchedGames: [CommunityRecipeMatchPreview]
    public let ignoredUnsafeFields: [String]

    public init(
        feedName: String,
        totalRecipes: Int,
        matchedGames: [CommunityRecipeMatchPreview],
        ignoredUnsafeFields: [String]
    ) {
        self.feedName = feedName
        self.totalRecipes = totalRecipes
        self.matchedGames = matchedGames
        self.ignoredUnsafeFields = ignoredUnsafeFields
    }
}

public enum CommunityFeedError: LocalizedError, Sendable, Equatable {
    case invalidURL(String)
    case unsupportedScheme(String)
    case httpFailure(Int)
    case invalidJSON(String)

    public var errorDescription: String? {
        switch self {
        case .invalidURL(let raw):
            return "Invalid feed URL: \(raw)"
        case .unsupportedScheme(let scheme):
            return "Unsupported URL scheme \"\(scheme)\". Only https:// and file:// (plus localhost http://) are allowed."
        case .httpFailure(let status):
            return "Failed to fetch feed (HTTP \(status))."
        case .invalidJSON(let detail):
            return "Invalid feed JSON: \(detail)"
        }
    }
}

private struct WrappedDictionaryFeed: Decodable {
    let name: String?
    let entries: [String: String]
}

public struct CommunityFeedManager: Sendable {
    public static let forbiddenRecipeKeys: Set<String> = [
        "dllOverrides", "dll_overrides",
        "customArguments", "custom_arguments",
        "env", "environment",
        "executablePath", "executable_path",
        "rootPath", "root_path",
        "command", "shell", "dxmtConfigOverride"
    ]

    public init() {}

    public func loadData(from urlString: String) async throws -> Data {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), let scheme = url.scheme?.lowercased() else {
            // Try treating raw filesystem path as file URL if it starts with /
            if trimmed.hasPrefix("/") {
                return try Data(contentsOf: URL(fileURLWithPath: trimmed))
            }
            throw CommunityFeedError.invalidURL(trimmed)
        }

        if scheme == "file" {
            return try Data(contentsOf: url)
        }

        let isLocalhostHTTP = scheme == "http" && (url.host == "127.0.0.1" || url.host == "localhost")
        guard scheme == "https" || isLocalhostHTTP else {
            throw CommunityFeedError.unsupportedScheme(scheme)
        }

        let (data, response) = try await URLSession.shared.data(from: url)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw CommunityFeedError.httpFailure(http.statusCode)
        }
        return data
    }

    public func parseDictionaryData(_ data: Data) throws -> (name: String?, entries: [String: String]) {
        if let wrapped = try? JSONDecoder().decode(WrappedDictionaryFeed.self, from: data) {
            return (wrapped.name, wrapped.entries)
        }
        do {
            let plain = try JSONDecoder().decode([String: String].self, from: data)
            return (nil, plain)
        } catch {
            throw CommunityFeedError.invalidJSON("Expected MTool key-value JSON object or { name, entries }.")
        }
    }

    public func parseRecipeFeedData(_ data: Data) throws -> (name: String?, recipes: [CommunityCompatibilityRecipe], ignoredUnsafeFields: [String]) {
        guard let rawRoot = try? JSONSerialization.jsonObject(with: data) else {
            throw CommunityFeedError.invalidJSON("Root is not valid JSON.")
        }

        let feedName: String?
        let rawRecipes: [Any]
        if let dict = rawRoot as? [String: Any], let list = dict["recipes"] as? [Any] {
            feedName = dict["name"] as? String
            rawRecipes = list
        } else if let list = rawRoot as? [Any] {
            feedName = nil
            rawRecipes = list
        } else {
            throw CommunityFeedError.invalidJSON("Expected an array of recipes or { name, recipes }.")
        }

        var unsafeFound: Set<String> = []
        var parsedRecipes: [CommunityCompatibilityRecipe] = []
        let decoder = JSONDecoder()

        for item in rawRecipes {
            guard let obj = item as? [String: Any] else { continue }
            for key in obj.keys where Self.forbiddenRecipeKeys.contains(key) {
                unsafeFound.insert(key)
            }
            if let itemData = try? JSONSerialization.data(withJSONObject: obj),
               let recipe = try? decoder.decode(CommunityCompatibilityRecipe.self, from: itemData) {
                parsedRecipes.append(recipe)
            }
        }

        return (feedName, parsedRecipes, unsafeFound.sorted())
    }

    public func fetchAndPreviewDictionary(
        from source: CommunityFeedSource,
        against dictionary: MToolDictionary
    ) async throws -> (entries: [String: String], preview: MToolMergePreview) {
        let data = try await loadData(from: source.urlString)
        let parsed = try parseDictionaryData(data)
        let preview = await dictionary.previewMerge(incoming: parsed.entries)
        return (parsed.entries, preview)
    }

    public func fetchAndPreviewRecipes(
        from source: CommunityFeedSource,
        matching games: [GameEntry]
    ) async throws -> CommunityRecipeFeedPreview {
        let data = try await loadData(from: source.urlString)
        let parsed = try parseRecipeFeedData(data)
        let preview = previewRecipes(
            parsed.recipes,
            feedName: parsed.name ?? source.name,
            matching: games,
            ignoredUnsafeFields: parsed.ignoredUnsafeFields
        )
        return preview
    }

    public func previewRecipes(
        _ recipes: [CommunityCompatibilityRecipe],
        feedName: String,
        matching games: [GameEntry],
        ignoredUnsafeFields: [String] = []
    ) -> CommunityRecipeFeedPreview {
        // Group games by engine + lowercased title; only match unambiguous unique games
        var gamesByKey: [String: [GameEntry]] = [:]
        for game in games {
            let key = "\(game.engine.rawValue)::\(game.title.lowercased())"
            gamesByKey[key, default: []].append(game)
        }

        var recipeCounts: [String: Int] = [:]
        for recipe in recipes {
            let key = "\(recipe.engine.rawValue)::\(recipe.title.lowercased())"
            recipeCounts[key, default: 0] += 1
        }

        var matched: [CommunityRecipeMatchPreview] = []
        for recipe in recipes {
            let key = "\(recipe.engine.rawValue)::\(recipe.title.lowercased())"
            guard recipeCounts[key] == 1,
                  let candidates = gamesByKey[key], candidates.count == 1,
                  let game = candidates.first else {
                continue
            }

            let changes = describeProposedChanges(recipe: recipe, for: game)
            let conflicts = describeExistingConflicts(recipe: recipe, for: game)
            matched.append(
                CommunityRecipeMatchPreview(
                    gameID: game.id,
                    gameTitle: game.displayTitle,
                    recipe: recipe,
                    proposedChanges: changes,
                    conflictsWithExistingOverrides: conflicts
                )
            )
        }

        return CommunityRecipeFeedPreview(
            feedName: feedName,
            totalRecipes: recipes.count,
            matchedGames: matched,
            ignoredUnsafeFields: ignoredUnsafeFields
        )
    }

    @discardableResult
    public func applyRecipe(
        _ recipe: CommunityCompatibilityRecipe,
        to game: inout GameEntry,
        overwriteExistingOverrides: Bool
    ) -> [String] {
        var applied: [String] = []

        if game.preferredBackend != recipe.recommendedBackend {
            if overwriteExistingOverrides {
                game.preferredBackend = recipe.recommendedBackend
                applied.append("backend=\(recipe.recommendedBackend.shortBadgeName)")
            }
        }
        if let encoding = recipe.encodingPreference, encoding != game.encodingPreference {
            if overwriteExistingOverrides || game.encodingPreference == .auto {
                game.encodingPreference = encoding
                applied.append("encoding=\(encoding.rawValue)")
            }
        }
        if let locale = recipe.localePreset, locale != game.localePreset {
            if overwriteExistingOverrides || game.localePreset == .auto {
                game.localePreset = locale
                applied.append("locale=\(locale.rawValue)")
            }
        }
        if let mode = recipe.enhancementMode, mode != game.enhancementModeOverride {
            if overwriteExistingOverrides || game.enhancementModeOverride == nil {
                game.enhancementModeOverride = mode
                applied.append("enhancement=\(mode.rawValue)")
            }
        }

        let hasWineFields = recipe.wineGraphicsBackend != nil
            || recipe.wineWindowsVersion != nil
            || recipe.wineEnableESync != nil
            || recipe.wineEnableRetinaMode != nil
            || recipe.wineMouseWarpOverride != nil

        if hasWineFields {
            var cfg = game.wineConfig ?? WineGameConfig()
            var wineChanged = false

            if let gfx = recipe.wineGraphicsBackend, gfx != cfg.graphicsBackend,
               (overwriteExistingOverrides || cfg.graphicsBackend == .auto) {
                cfg.graphicsBackend = gfx
                applied.append("wineGraphics=\(gfx.rawValue)")
                wineChanged = true
            }
            if let winVer = recipe.wineWindowsVersion, winVer != cfg.windowsVersion,
               (overwriteExistingOverrides || game.wineConfig == nil || cfg.windowsVersion == .win10) {
                cfg.windowsVersion = winVer
                applied.append("windowsVersion=\(winVer.rawValue)")
                wineChanged = true
            }
            if let esync = recipe.wineEnableESync, esync != cfg.enableESync,
               (overwriteExistingOverrides || game.wineConfig == nil) {
                cfg.enableESync = esync
                applied.append("esync=\(esync)")
                wineChanged = true
            }
            if let retina = recipe.wineEnableRetinaMode, retina != cfg.enableRetinaMode,
               (overwriteExistingOverrides || game.wineConfig == nil) {
                cfg.enableRetinaMode = retina
                applied.append("retina=\(retina)")
                wineChanged = true
            }
            if let warp = recipe.wineMouseWarpOverride, warp != .inherit, warp != cfg.mouseWarpOverride,
               (overwriteExistingOverrides || cfg.mouseWarpOverride == .inherit) {
                cfg.mouseWarpOverride = warp
                applied.append("mouseWarp=\(warp.rawValue)")
                wineChanged = true
            }
            if wineChanged {
                game.wineConfig = cfg
            }
        }

        return applied
    }

    private func describeProposedChanges(recipe: CommunityCompatibilityRecipe, for game: GameEntry) -> [String] {
        var items: [String] = []
        if game.preferredBackend != recipe.recommendedBackend {
            items.append("Backend → \(recipe.recommendedBackend.shortBadgeName)")
        }
        if let enc = recipe.encodingPreference, enc != game.encodingPreference {
            items.append("Encoding → \(enc.rawValue)")
        }
        if let loc = recipe.localePreset, loc != game.localePreset {
            items.append("Locale → \(loc.rawValue)")
        }
        if let mode = recipe.enhancementMode, mode != game.enhancementModeOverride {
            items.append("Enhancement → \(mode.title(.en))")
        }
        if let gfx = recipe.wineGraphicsBackend, gfx != (game.wineConfig?.graphicsBackend ?? .auto) {
            items.append("Wine Graphics → \(gfx.rawValue)")
        }
        if let ver = recipe.wineWindowsVersion, ver != (game.wineConfig?.windowsVersion ?? .win10) {
            items.append("Windows → \(ver.rawValue)")
        }
        if let esync = recipe.wineEnableESync, esync != (game.wineConfig?.enableESync ?? true) {
            items.append("ESync → \(esync ? "ON" : "OFF")")
        }
        if let retina = recipe.wineEnableRetinaMode, retina != (game.wineConfig?.enableRetinaMode ?? false) {
            items.append("Retina → \(retina ? "ON" : "OFF")")
        }
        if let warp = recipe.wineMouseWarpOverride, warp != .inherit, warp != (game.wineConfig?.mouseWarpOverride ?? .inherit) {
            items.append("MouseWarp → \(warp.rawValue)")
        }
        return items
    }

    private func describeExistingConflicts(recipe: CommunityCompatibilityRecipe, for game: GameEntry) -> [String] {
        var conflicts: [String] = []
        if game.preferredBackend != recipe.recommendedBackend {
            conflicts.append("Backend (\(game.preferredBackend.shortBadgeName))")
        }
        if let enc = recipe.encodingPreference, game.encodingPreference != .auto, enc != game.encodingPreference {
            conflicts.append("Encoding (\(game.encodingPreference.rawValue))")
        }
        if let loc = recipe.localePreset, game.localePreset != .auto, loc != game.localePreset {
            conflicts.append("Locale (\(game.localePreset.rawValue))")
        }
        if let mode = recipe.enhancementMode, let existing = game.enhancementModeOverride, existing != mode {
            conflicts.append("Enhancement (\(existing.title(.en)))")
        }
        if let cfg = game.wineConfig {
            if let gfx = recipe.wineGraphicsBackend, cfg.graphicsBackend != .auto, gfx != cfg.graphicsBackend {
                conflicts.append("Wine Graphics (\(cfg.graphicsBackend.rawValue))")
            }
            if let warp = recipe.wineMouseWarpOverride, warp != .inherit, cfg.mouseWarpOverride != .inherit, warp != cfg.mouseWarpOverride {
                conflicts.append("MouseWarp (\(cfg.mouseWarpOverride.rawValue))")
            }
        }
        return conflicts
    }
}
