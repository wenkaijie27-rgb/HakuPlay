import CoreGraphics
import Foundation
import Observation

@MainActor
@Observable
public final class AppSettings {
    private static let defaultsKey = "HakuPlay.AppSettings.v1"

    private struct StoragePayload: Codable {
        var appLanguage: AppLanguage = .system
        var appAppearanceMode: AppAppearanceMode = .system
        var buttonHoverStyle: ButtonHoverStyle = .appleTVParallax
        var hasCompletedOnboarding: Bool = false
        var keepResidentInMenuBar: Bool = true
        var confirmQuitWithRunningGames: Bool = true
        var defaultGameSpeed: Double = 1.0
        var defaultGameVolume: Double = 1.0
        var defaultStartMuted: Bool = false
        var autoSnapshotBeforeTrainer: Bool = true
        var enhancementMode: EnhancementMode?
        var enhancementLimit: EnhancementLimit = .window
        var defaultUpscaleFactor: HDUpscaleFactor = .off1x
        var upscaleStyle: HDUpscaleStyle = .artworkAndText
        var sessionBarLayout: SessionLayout?
        var sessionPopupLayout: SessionLayout?
        var showSessionBarFPS: Bool = true
        var showSessionBarMemory: Bool = true
        var showSessionBarCPU: Bool = false
        var showSessionBarSpeed: Bool = true
        var showSessionBarAudio: Bool = true
        var showSessionBarUpscale: Bool = true
        var showSessionBarLogs: Bool = true
        var autoCheckAppUpdates: Bool = true
        var autoDownloadAppUpdates: Bool = true
        var lastAppUpdateCheckTime: TimeInterval = 0
        var skippedAppUpdateVersion: String = ""
        var popoverWidgets: [HakuPopoverWidgetID] = HakuPopoverLayoutPreset.fullLauncher.widgets
        var popoverWidgetSpans: [String: HakuPopoverWidgetSpan] = [:]
        var popoverCustomWidth: Double = 0
        var popoverCustomHeight: Double = 0
        var pinnedMenuBarItems: [HakuMenuBarPinID] = []
        var showTelemetryInMenuBarOnlyWhenGaming: Bool = true
        var catalogSources: [GameCatalogSource] = GameSourceCatalog.defaultPresets()
        var communityFeeds: [CommunityFeedSource] = []
        var runtimeDefaults: GlobalRuntimeDefaults = GlobalRuntimeDefaults()

        init() {}

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            appLanguage = try c.decodeIfPresent(AppLanguage.self, forKey: .appLanguage) ?? .system
            appAppearanceMode = try c.decodeIfPresent(AppAppearanceMode.self, forKey: .appAppearanceMode) ?? .system
            buttonHoverStyle = try c.decodeIfPresent(ButtonHoverStyle.self, forKey: .buttonHoverStyle) ?? .appleTVParallax
            hasCompletedOnboarding = try c.decodeIfPresent(Bool.self, forKey: .hasCompletedOnboarding) ?? false
            keepResidentInMenuBar = try c.decodeIfPresent(Bool.self, forKey: .keepResidentInMenuBar) ?? true
            confirmQuitWithRunningGames = try c.decodeIfPresent(Bool.self, forKey: .confirmQuitWithRunningGames) ?? true
            defaultGameSpeed = try c.decodeIfPresent(Double.self, forKey: .defaultGameSpeed) ?? 1.0
            defaultGameVolume = try c.decodeIfPresent(Double.self, forKey: .defaultGameVolume) ?? 1.0
            defaultStartMuted = try c.decodeIfPresent(Bool.self, forKey: .defaultStartMuted) ?? false
            autoSnapshotBeforeTrainer = try c.decodeIfPresent(Bool.self, forKey: .autoSnapshotBeforeTrainer) ?? true
            enhancementMode = try? c.decode(EnhancementMode.self, forKey: .enhancementMode)
            enhancementLimit = (try? c.decode(EnhancementLimit.self, forKey: .enhancementLimit)) ?? .window
            defaultUpscaleFactor = try c.decodeIfPresent(HDUpscaleFactor.self, forKey: .defaultUpscaleFactor) ?? .off1x
            upscaleStyle = try c.decodeIfPresent(HDUpscaleStyle.self, forKey: .upscaleStyle) ?? .artworkAndText
            sessionBarLayout = try c.decodeIfPresent(SessionLayout.self, forKey: .sessionBarLayout)
            sessionPopupLayout = try c.decodeIfPresent(SessionLayout.self, forKey: .sessionPopupLayout)
            showSessionBarFPS = try c.decodeIfPresent(Bool.self, forKey: .showSessionBarFPS) ?? true
            showSessionBarMemory = try c.decodeIfPresent(Bool.self, forKey: .showSessionBarMemory) ?? true
            showSessionBarCPU = try c.decodeIfPresent(Bool.self, forKey: .showSessionBarCPU) ?? false
            showSessionBarSpeed = try c.decodeIfPresent(Bool.self, forKey: .showSessionBarSpeed) ?? true
            showSessionBarAudio = try c.decodeIfPresent(Bool.self, forKey: .showSessionBarAudio) ?? true
            showSessionBarUpscale = try c.decodeIfPresent(Bool.self, forKey: .showSessionBarUpscale) ?? true
            showSessionBarLogs = try c.decodeIfPresent(Bool.self, forKey: .showSessionBarLogs) ?? true
            autoCheckAppUpdates = try c.decodeIfPresent(Bool.self, forKey: .autoCheckAppUpdates) ?? true
            autoDownloadAppUpdates = try c.decodeIfPresent(Bool.self, forKey: .autoDownloadAppUpdates) ?? true
            lastAppUpdateCheckTime = try c.decodeIfPresent(TimeInterval.self, forKey: .lastAppUpdateCheckTime) ?? 0
            skippedAppUpdateVersion = try c.decodeIfPresent(String.self, forKey: .skippedAppUpdateVersion) ?? ""
            popoverWidgets = try c.decodeIfPresent([HakuPopoverWidgetID].self, forKey: .popoverWidgets) ?? HakuPopoverLayoutPreset.fullLauncher.widgets
            popoverWidgetSpans = try c.decodeIfPresent([String: HakuPopoverWidgetSpan].self, forKey: .popoverWidgetSpans) ?? [:]
            popoverCustomWidth = try c.decodeIfPresent(Double.self, forKey: .popoverCustomWidth) ?? 0
            popoverCustomHeight = try c.decodeIfPresent(Double.self, forKey: .popoverCustomHeight) ?? 0
            pinnedMenuBarItems = try c.decodeIfPresent([HakuMenuBarPinID].self, forKey: .pinnedMenuBarItems) ?? []
            showTelemetryInMenuBarOnlyWhenGaming = try c.decodeIfPresent(Bool.self, forKey: .showTelemetryInMenuBarOnlyWhenGaming) ?? true
            catalogSources = try c.decodeIfPresent([GameCatalogSource].self, forKey: .catalogSources) ?? GameSourceCatalog.defaultPresets()
            communityFeeds = try c.decodeIfPresent([CommunityFeedSource].self, forKey: .communityFeeds) ?? []
            runtimeDefaults = try c.decodeIfPresent(GlobalRuntimeDefaults.self, forKey: .runtimeDefaults) ?? GlobalRuntimeDefaults()
        }
    }

    private let defaults: UserDefaults
    private var isLoading = false
    @ObservationIgnored private var storedPayload: StoragePayload

    public var appLanguage: AppLanguage {
        didSet { storedPayload.appLanguage = appLanguage; persistPayload() }
    }

    public var appAppearanceMode: AppAppearanceMode {
        didSet { storedPayload.appAppearanceMode = appAppearanceMode; persistPayload() }
    }

    public var buttonHoverStyle: ButtonHoverStyle {
        didSet { storedPayload.buttonHoverStyle = buttonHoverStyle; persistPayload() }
    }

    public var hasCompletedOnboarding: Bool {
        didSet { storedPayload.hasCompletedOnboarding = hasCompletedOnboarding; persistPayload() }
    }

    public var keepResidentInMenuBar: Bool {
        didSet { storedPayload.keepResidentInMenuBar = keepResidentInMenuBar; persistPayload() }
    }

    public var confirmQuitWithRunningGames: Bool {
        didSet { storedPayload.confirmQuitWithRunningGames = confirmQuitWithRunningGames; persistPayload() }
    }

    public var defaultGameSpeed: Double {
        didSet {
            let clamped = Self.clampSpeed(defaultGameSpeed)
            if defaultGameSpeed != clamped {
                defaultGameSpeed = clamped
                return
            }
            storedPayload.defaultGameSpeed = defaultGameSpeed
            persistPayload()
        }
    }

    public var defaultGameVolume: Double {
        didSet {
            let clamped = Self.clampVolume(defaultGameVolume)
            if defaultGameVolume != clamped {
                defaultGameVolume = clamped
                return
            }
            storedPayload.defaultGameVolume = defaultGameVolume
            persistPayload()
        }
    }

    public var defaultStartMuted: Bool {
        didSet { storedPayload.defaultStartMuted = defaultStartMuted; persistPayload() }
    }

    public var autoSnapshotBeforeTrainer: Bool {
        didSet { storedPayload.autoSnapshotBeforeTrainer = autoSnapshotBeforeTrainer; persistPayload() }
    }

    public var enhancementMode: EnhancementMode? {
        didSet { storedPayload.enhancementMode = enhancementMode; persistPayload() }
    }
    public var enhancementLimit: EnhancementLimit {
        didSet { storedPayload.enhancementLimit = enhancementLimit; persistPayload() }
    }

    public var defaultUpscaleFactor: HDUpscaleFactor {
        didSet { storedPayload.defaultUpscaleFactor = defaultUpscaleFactor; persistPayload() }
    }

    public var upscaleStyle: HDUpscaleStyle {
        didSet { storedPayload.upscaleStyle = upscaleStyle; persistPayload() }
    }

    public var sessionBarLayout: SessionLayout? {
        didSet { storedPayload.sessionBarLayout = sessionBarLayout; persistPayload() }
    }
    public var sessionPopupLayout: SessionLayout? {
        didSet { storedPayload.sessionPopupLayout = sessionPopupLayout; persistPayload() }
    }
    public var showSessionBarFPS: Bool {
        didSet { storedPayload.showSessionBarFPS = showSessionBarFPS; persistPayload() }
    }

    public var showSessionBarMemory: Bool {
        didSet { storedPayload.showSessionBarMemory = showSessionBarMemory; persistPayload() }
    }

    public var showSessionBarCPU: Bool {
        didSet { storedPayload.showSessionBarCPU = showSessionBarCPU; persistPayload() }
    }

    public var showSessionBarSpeed: Bool {
        didSet { storedPayload.showSessionBarSpeed = showSessionBarSpeed; persistPayload() }
    }

    public var showSessionBarAudio: Bool {
        didSet { storedPayload.showSessionBarAudio = showSessionBarAudio; persistPayload() }
    }

    public var showSessionBarUpscale: Bool {
        didSet { storedPayload.showSessionBarUpscale = showSessionBarUpscale; persistPayload() }
    }

    public var showSessionBarLogs: Bool {
        didSet { storedPayload.showSessionBarLogs = showSessionBarLogs; persistPayload() }
    }

    public var autoCheckAppUpdates: Bool {
        didSet { storedPayload.autoCheckAppUpdates = autoCheckAppUpdates; persistPayload() }
    }

    public var autoDownloadAppUpdates: Bool {
        didSet { storedPayload.autoDownloadAppUpdates = autoDownloadAppUpdates; persistPayload() }
    }

    public var lastAppUpdateCheckTime: TimeInterval {
        didSet { storedPayload.lastAppUpdateCheckTime = lastAppUpdateCheckTime; persistPayload() }
    }

    public var skippedAppUpdateVersion: String {
        didSet { storedPayload.skippedAppUpdateVersion = skippedAppUpdateVersion; persistPayload() }
    }

    public var popoverWidgets: [HakuPopoverWidgetID] {
        didSet { storedPayload.popoverWidgets = popoverWidgets; persistPayload() }
    }

    public var popoverWidgetSpans: [String: HakuPopoverWidgetSpan] {
        didSet { storedPayload.popoverWidgetSpans = popoverWidgetSpans; persistPayload() }
    }

    public var popoverCustomWidth: Double {
        didSet { storedPayload.popoverCustomWidth = popoverCustomWidth; persistPayload() }
    }

    public var popoverCustomHeight: Double {
        didSet { storedPayload.popoverCustomHeight = popoverCustomHeight; persistPayload() }
    }

    public var pinnedMenuBarItems: [HakuMenuBarPinID] {
        didSet { storedPayload.pinnedMenuBarItems = pinnedMenuBarItems; persistPayload() }
    }

    public var showTelemetryInMenuBarOnlyWhenGaming: Bool {
        didSet { storedPayload.showTelemetryInMenuBarOnlyWhenGaming = showTelemetryInMenuBarOnlyWhenGaming; persistPayload() }
    }

    public var catalogSources: [GameCatalogSource] {
        didSet { storedPayload.catalogSources = catalogSources; persistPayload() }
    }

    public var communityFeeds: [CommunityFeedSource] {
        didSet { storedPayload.communityFeeds = communityFeeds; persistPayload() }
    }

    public var runtimeDefaults: GlobalRuntimeDefaults {
        didSet { storedPayload.runtimeDefaults = runtimeDefaults; persistPayload() }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let decodedPayload: StoragePayload
        if let data = defaults.data(forKey: Self.defaultsKey),
           let decoded = try? JSONDecoder().decode(StoragePayload.self, from: data) {
            decodedPayload = decoded
        } else {
            decodedPayload = StoragePayload()
        }

        var normalizedPayload = decodedPayload
        normalizedPayload.defaultGameSpeed = Self.clampSpeed(decodedPayload.defaultGameSpeed)
        normalizedPayload.defaultGameVolume = Self.clampVolume(decodedPayload.defaultGameVolume)
        normalizedPayload.popoverWidgets = decodedPayload.popoverWidgets.isEmpty ? HakuPopoverLayoutPreset.fullLauncher.widgets : decodedPayload.popoverWidgets
        normalizedPayload.catalogSources = Self.mergePresets(with: decodedPayload.catalogSources)
        self.storedPayload = normalizedPayload

        self.isLoading = true
        self.appLanguage = normalizedPayload.appLanguage
        self.appAppearanceMode = normalizedPayload.appAppearanceMode
        self.buttonHoverStyle = normalizedPayload.buttonHoverStyle
        self.hasCompletedOnboarding = normalizedPayload.hasCompletedOnboarding
        self.keepResidentInMenuBar = normalizedPayload.keepResidentInMenuBar
        self.confirmQuitWithRunningGames = normalizedPayload.confirmQuitWithRunningGames
        self.defaultGameSpeed = normalizedPayload.defaultGameSpeed
        self.defaultGameVolume = normalizedPayload.defaultGameVolume
        self.defaultStartMuted = normalizedPayload.defaultStartMuted
        self.autoSnapshotBeforeTrainer = normalizedPayload.autoSnapshotBeforeTrainer
        self.enhancementMode = normalizedPayload.enhancementMode
        self.enhancementLimit = normalizedPayload.enhancementLimit
        self.defaultUpscaleFactor = normalizedPayload.defaultUpscaleFactor
        self.upscaleStyle = normalizedPayload.upscaleStyle
        self.sessionBarLayout = normalizedPayload.sessionBarLayout
        self.sessionPopupLayout = normalizedPayload.sessionPopupLayout
        self.showSessionBarFPS = normalizedPayload.showSessionBarFPS
        self.showSessionBarMemory = normalizedPayload.showSessionBarMemory
        self.showSessionBarCPU = normalizedPayload.showSessionBarCPU
        self.showSessionBarSpeed = normalizedPayload.showSessionBarSpeed
        self.showSessionBarAudio = normalizedPayload.showSessionBarAudio
        self.showSessionBarUpscale = normalizedPayload.showSessionBarUpscale
        self.showSessionBarLogs = normalizedPayload.showSessionBarLogs
        self.autoCheckAppUpdates = normalizedPayload.autoCheckAppUpdates
        self.autoDownloadAppUpdates = normalizedPayload.autoDownloadAppUpdates
        self.lastAppUpdateCheckTime = normalizedPayload.lastAppUpdateCheckTime
        self.skippedAppUpdateVersion = normalizedPayload.skippedAppUpdateVersion
        self.popoverWidgets = normalizedPayload.popoverWidgets
        self.popoverWidgetSpans = normalizedPayload.popoverWidgetSpans
        self.popoverCustomWidth = normalizedPayload.popoverCustomWidth
        self.popoverCustomHeight = normalizedPayload.popoverCustomHeight
        self.pinnedMenuBarItems = normalizedPayload.pinnedMenuBarItems
        self.showTelemetryInMenuBarOnlyWhenGaming = normalizedPayload.showTelemetryInMenuBarOnlyWhenGaming
        self.catalogSources = normalizedPayload.catalogSources
        self.communityFeeds = normalizedPayload.communityFeeds
        self.runtimeDefaults = normalizedPayload.runtimeDefaults
        self.isLoading = false
    }

    public func isPinnedToMenuBar(_ pin: HakuMenuBarPinID) -> Bool {
        pinnedMenuBarItems.contains(pin)
    }

    public func toggleMenuBarPin(_ pin: HakuMenuBarPinID) {
        if let idx = pinnedMenuBarItems.firstIndex(of: pin) {
            pinnedMenuBarItems.remove(at: idx)
        } else {
            pinnedMenuBarItems.append(pin)
        }
    }

    public func pinToMenuBar(_ pin: HakuMenuBarPinID, at index: Int? = nil) {
        var next = pinnedMenuBarItems.filter { $0 != pin }
        if let index {
            let clamped = min(next.count, max(0, index))
            next.insert(pin, at: clamped)
        } else {
            next.append(pin)
        }
        pinnedMenuBarItems = next
    }

    public func unpinFromMenuBar(_ pin: HakuMenuBarPinID) {
        pinnedMenuBarItems.removeAll { $0 == pin }
    }

    public static func clampSpeed(_ value: Double) -> Double {
        let rounded = (value * 10.0).rounded() / 10.0
        return min(5.0, max(0.5, rounded))
    }

    public static func clampVolume(_ value: Double) -> Double {
        min(1.0, max(0.0, value))
    }

    public func span(for widget: HakuPopoverWidgetID) -> HakuPopoverWidgetSpan {
        (popoverWidgetSpans[widget.rawValue] ?? widget.defaultSpan)
            .clamped(minSpan: widget.minSpan, maxSpan: widget.maxSpan)
    }

    public func setSpan(_ span: HakuPopoverWidgetSpan, for widget: HakuPopoverWidgetID) {
        popoverWidgetSpans[widget.rawValue] = span.clamped(minSpan: widget.minSpan, maxSpan: widget.maxSpan)
    }

    public func resolvedWidgetSpansMap() -> [HakuPopoverWidgetID: HakuPopoverWidgetSpan] {
        var map: [HakuPopoverWidgetID: HakuPopoverWidgetSpan] = [:]
        for widget in HakuPopoverWidgetID.allCases {
            map[widget] = span(for: widget)
        }
        return map
    }

    public func resetPopoverLayout() {
        popoverWidgets = HakuPopoverLayoutPreset.fullLauncher.widgets
        popoverWidgetSpans = [:]
        popoverCustomWidth = 0
        popoverCustomHeight = 0
    }

    public func effectivePopoverSize() -> CGSize {
        let w = popoverCustomWidth > 100 ? min(640, max(290, popoverCustomWidth)) : 384
        let h = popoverCustomHeight > 100 ? min(720, max(320, popoverCustomHeight)) : 520
        return CGSize(width: w, height: h)
    }

    public func applyCatalogSources(_ incoming: [GameCatalogSource]) {
        catalogSources = Self.mergePresets(with: incoming)
    }

    private func persistPayload() {
        guard !isLoading else { return }
        if let data = try? JSONEncoder().encode(storedPayload) {
            defaults.set(data, forKey: Self.defaultsKey)
        }
    }

    private static func mergePresets(with stored: [GameCatalogSource]) -> [GameCatalogSource] {
        let defaults = GameSourceCatalog.defaultPresets()
        var byID = Dictionary(uniqueKeysWithValues: stored.map { ($0.id, $0) })
        var merged: [GameCatalogSource] = defaults.map { preset in
            if let existing = byID.removeValue(forKey: preset.id) {
                var copy = preset
                copy.isEnabled = existing.isEnabled
                return copy
            }
            return preset
        }
        for custom in stored where !custom.isBuiltInPreset && byID[custom.id] != nil {
            merged.append(custom)
        }
        return merged
    }
}
