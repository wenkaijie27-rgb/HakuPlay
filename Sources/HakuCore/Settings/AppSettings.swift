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
        var enableHDUpscaling: Bool = true
        var upscaleStyle: HDUpscaleStyle = .auto
        var upscaleWindowPreset: UpscaleWindowPreset = .large1_5x
        var autoAttachUpscalerOnLaunch: Bool = true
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
            enableHDUpscaling = try c.decodeIfPresent(Bool.self, forKey: .enableHDUpscaling) ?? true
            upscaleStyle = try c.decodeIfPresent(HDUpscaleStyle.self, forKey: .upscaleStyle) ?? .auto
            upscaleWindowPreset = try c.decodeIfPresent(UpscaleWindowPreset.self, forKey: .upscaleWindowPreset) ?? .large1_5x
            autoAttachUpscalerOnLaunch = try c.decodeIfPresent(Bool.self, forKey: .autoAttachUpscalerOnLaunch) ?? true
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
        }
    }

    private let defaults: UserDefaults
    private var isLoading = false

    public var appLanguage: AppLanguage {
        didSet { saveIfNeeded() }
    }

    public var appAppearanceMode: AppAppearanceMode {
        didSet { saveIfNeeded() }
    }

    public var buttonHoverStyle: ButtonHoverStyle {
        didSet { saveIfNeeded() }
    }

    public var hasCompletedOnboarding: Bool {
        didSet { saveIfNeeded() }
    }

    public var keepResidentInMenuBar: Bool {
        didSet { saveIfNeeded() }
    }

    public var confirmQuitWithRunningGames: Bool {
        didSet { saveIfNeeded() }
    }

    public var defaultGameSpeed: Double {
        didSet {
            let clamped = Self.clampSpeed(defaultGameSpeed)
            if defaultGameSpeed != clamped {
                defaultGameSpeed = clamped
                return
            }
            saveIfNeeded()
        }
    }

    public var defaultGameVolume: Double {
        didSet {
            let clamped = Self.clampVolume(defaultGameVolume)
            if defaultGameVolume != clamped {
                defaultGameVolume = clamped
                return
            }
            saveIfNeeded()
        }
    }

    public var defaultStartMuted: Bool {
        didSet { saveIfNeeded() }
    }

    public var autoSnapshotBeforeTrainer: Bool {
        didSet { saveIfNeeded() }
    }

    public var enableHDUpscaling: Bool {
        didSet { saveIfNeeded() }
    }

    public var upscaleStyle: HDUpscaleStyle {
        didSet { saveIfNeeded() }
    }

    public var upscaleWindowPreset: UpscaleWindowPreset {
        didSet { saveIfNeeded() }
    }

    public var autoAttachUpscalerOnLaunch: Bool {
        didSet { saveIfNeeded() }
    }

    public var autoCheckAppUpdates: Bool {
        didSet { saveIfNeeded() }
    }

    public var autoDownloadAppUpdates: Bool {
        didSet { saveIfNeeded() }
    }

    public var lastAppUpdateCheckTime: TimeInterval {
        didSet { saveIfNeeded() }
    }

    public var skippedAppUpdateVersion: String {
        didSet { saveIfNeeded() }
    }

    public var popoverWidgets: [HakuPopoverWidgetID] {
        didSet { saveIfNeeded() }
    }

    public var popoverWidgetSpans: [String: HakuPopoverWidgetSpan] {
        didSet { saveIfNeeded() }
    }

    public var popoverCustomWidth: Double {
        didSet { saveIfNeeded() }
    }

    public var popoverCustomHeight: Double {
        didSet { saveIfNeeded() }
    }

    public var pinnedMenuBarItems: [HakuMenuBarPinID] {
        didSet { saveIfNeeded() }
    }

    public var showTelemetryInMenuBarOnlyWhenGaming: Bool {
        didSet { saveIfNeeded() }
    }

    public var catalogSources: [GameCatalogSource] {
        didSet { saveIfNeeded() }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let payload: StoragePayload
        if let data = defaults.data(forKey: Self.defaultsKey),
           let decoded = try? JSONDecoder().decode(StoragePayload.self, from: data) {
            payload = decoded
        } else {
            payload = StoragePayload()
        }

        self.isLoading = true
        self.appLanguage = payload.appLanguage
        self.appAppearanceMode = payload.appAppearanceMode
        self.buttonHoverStyle = payload.buttonHoverStyle
        self.hasCompletedOnboarding = payload.hasCompletedOnboarding
        self.keepResidentInMenuBar = payload.keepResidentInMenuBar
        self.confirmQuitWithRunningGames = payload.confirmQuitWithRunningGames
        self.defaultGameSpeed = Self.clampSpeed(payload.defaultGameSpeed)
        self.defaultGameVolume = Self.clampVolume(payload.defaultGameVolume)
        self.defaultStartMuted = payload.defaultStartMuted
        self.autoSnapshotBeforeTrainer = payload.autoSnapshotBeforeTrainer
        self.enableHDUpscaling = payload.enableHDUpscaling
        self.upscaleStyle = payload.upscaleStyle
        self.upscaleWindowPreset = payload.upscaleWindowPreset
        self.autoAttachUpscalerOnLaunch = payload.autoAttachUpscalerOnLaunch
        self.autoCheckAppUpdates = payload.autoCheckAppUpdates
        self.autoDownloadAppUpdates = payload.autoDownloadAppUpdates
        self.lastAppUpdateCheckTime = payload.lastAppUpdateCheckTime
        self.skippedAppUpdateVersion = payload.skippedAppUpdateVersion
        self.popoverWidgets = payload.popoverWidgets.isEmpty ? HakuPopoverLayoutPreset.fullLauncher.widgets : payload.popoverWidgets
        self.popoverWidgetSpans = payload.popoverWidgetSpans
        self.popoverCustomWidth = payload.popoverCustomWidth
        self.popoverCustomHeight = payload.popoverCustomHeight
        self.pinnedMenuBarItems = payload.pinnedMenuBarItems
        self.showTelemetryInMenuBarOnlyWhenGaming = payload.showTelemetryInMenuBarOnlyWhenGaming
        self.catalogSources = Self.mergePresets(with: payload.catalogSources)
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

    private func saveIfNeeded() {
        guard !isLoading else { return }
        var payload = StoragePayload()
        payload.appLanguage = appLanguage
        payload.appAppearanceMode = appAppearanceMode
        payload.buttonHoverStyle = buttonHoverStyle
        payload.hasCompletedOnboarding = hasCompletedOnboarding
        payload.keepResidentInMenuBar = keepResidentInMenuBar
        payload.confirmQuitWithRunningGames = confirmQuitWithRunningGames
        payload.defaultGameSpeed = defaultGameSpeed
        payload.defaultGameVolume = defaultGameVolume
        payload.defaultStartMuted = defaultStartMuted
        payload.autoSnapshotBeforeTrainer = autoSnapshotBeforeTrainer
        payload.enableHDUpscaling = enableHDUpscaling
        payload.upscaleStyle = upscaleStyle
        payload.upscaleWindowPreset = upscaleWindowPreset
        payload.autoAttachUpscalerOnLaunch = autoAttachUpscalerOnLaunch
        payload.autoCheckAppUpdates = autoCheckAppUpdates
        payload.autoDownloadAppUpdates = autoDownloadAppUpdates
        payload.lastAppUpdateCheckTime = lastAppUpdateCheckTime
        payload.skippedAppUpdateVersion = skippedAppUpdateVersion
        payload.popoverWidgets = popoverWidgets
        payload.popoverWidgetSpans = popoverWidgetSpans
        payload.popoverCustomWidth = popoverCustomWidth
        payload.popoverCustomHeight = popoverCustomHeight
        payload.pinnedMenuBarItems = pinnedMenuBarItems
        payload.showTelemetryInMenuBarOnlyWhenGaming = showTelemetryInMenuBarOnlyWhenGaming
        payload.catalogSources = catalogSources
        if let data = try? JSONEncoder().encode(payload) {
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
