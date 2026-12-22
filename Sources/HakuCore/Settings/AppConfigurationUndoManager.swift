import Foundation
import Observation

public struct AppConfigurationState: Codable, Equatable, Sendable {
    public var settings: HakuPlaySettingsSnapshot
    public var translation: TranslationSettings
    public var gameEntrySnapshots: [GameEntry]?

    public init(
        settings: HakuPlaySettingsSnapshot,
        translation: TranslationSettings,
        gameEntrySnapshots: [GameEntry]? = nil
    ) {
        self.settings = settings
        self.translation = translation
        self.gameEntrySnapshots = gameEntrySnapshots
    }
}

public enum ConfigUndoScope: String, Codable, Sendable, Equatable {
    case general
    case appearanceAndPopover
    case gameplayAndBoost
    case advancedRuntime
    case translationAndOCR
    case allSettings
}

public struct ConfigUndoEntry: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let timestamp: Date
    public let scope: ConfigUndoScope
    public let coalesceKey: String?
    public let titleZh: String
    public let titleEn: String
    public let before: AppConfigurationState
    public let after: AppConfigurationState

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        scope: ConfigUndoScope,
        coalesceKey: String? = nil,
        titleZh: String,
        titleEn: String,
        before: AppConfigurationState,
        after: AppConfigurationState
    ) {
        self.id = id
        self.timestamp = timestamp
        self.scope = scope
        self.coalesceKey = coalesceKey
        self.titleZh = titleZh
        self.titleEn = titleEn
        self.before = before
        self.after = after
    }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        L10n.t(titleZh, titleEn, lang)
    }
}

/// App-wide transactional undo/redo stack for settings, popover layout, runtime defaults, and resets.
@MainActor
@Observable
public final class AppConfigurationUndoManager {
    public let maxHistoryCount: Int
    public let coalesceWindowSeconds: TimeInterval

    private var undoStack: [ConfigUndoEntry] = []
    private var redoStack: [ConfigUndoEntry] = []

    public var canUndo: Bool { !undoStack.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }
    public var undoCount: Int { undoStack.count }
    public var redoCount: Int { redoStack.count }

    public init(maxHistoryCount: Int = 50, coalesceWindowSeconds: TimeInterval = 0.8) {
        self.maxHistoryCount = max(1, maxHistoryCount)
        self.coalesceWindowSeconds = max(0, coalesceWindowSeconds)
    }

    public func nextUndoTitle(_ lang: AppLanguage) -> String? {
        undoStack.last?.localizedTitle(lang)
    }

    public func nextRedoTitle(_ lang: AppLanguage) -> String? {
        redoStack.last?.localizedTitle(lang)
    }

    public func record(
        scope: ConfigUndoScope,
        coalesceKey: String? = nil,
        titleZh: String,
        titleEn: String,
        before: AppConfigurationState,
        after: AppConfigurationState,
        at timestamp: Date = Date()
    ) {
        guard before != after else { return }

        if let key = coalesceKey, !key.isEmpty,
           let last = undoStack.last,
           last.scope == scope,
           last.coalesceKey == key,
           timestamp.timeIntervalSince(last.timestamp) <= coalesceWindowSeconds {
            let merged = ConfigUndoEntry(
                id: last.id,
                timestamp: timestamp,
                scope: scope,
                coalesceKey: key,
                titleZh: titleZh,
                titleEn: titleEn,
                before: last.before,
                after: after
            )
            undoStack[undoStack.count - 1] = merged
            if merged.before == merged.after {
                undoStack.removeLast()
            }
            redoStack.removeAll()
            return
        }

        undoStack.append(ConfigUndoEntry(
            timestamp: timestamp,
            scope: scope,
            coalesceKey: coalesceKey,
            titleZh: titleZh,
            titleEn: titleEn,
            before: before,
            after: after
        ))
        if undoStack.count > maxHistoryCount {
            undoStack.removeFirst(undoStack.count - maxHistoryCount)
        }
        redoStack.removeAll()
    }

    public func undo() -> ConfigUndoEntry? {
        guard let entry = undoStack.popLast() else { return nil }
        redoStack.append(entry)
        return entry
    }

    public func redo() -> ConfigUndoEntry? {
        guard let entry = redoStack.popLast() else { return nil }
        undoStack.append(entry)
        return entry
    }

    public func clear() {
        undoStack.removeAll()
        redoStack.removeAll()
    }
}
