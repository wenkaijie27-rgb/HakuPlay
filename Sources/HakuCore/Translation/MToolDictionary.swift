import Foundation

public enum MToolMergeStrategy: String, CaseIterable, Identifiable, Sendable {
    case fillMissingOnly
    case overwriteExisting

    public var id: String { rawValue }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .fillMissingOnly:
            return L10n.t("仅补充缺失词条（安全默认）", "Fill missing entries only (safe default)", lang)
        case .overwriteExisting:
            return L10n.t("覆盖已有冲突词条", "Overwrite conflicting entries", lang)
        }
    }
}

public struct MToolConflictSample: Sendable, Equatable, Identifiable {
    public let id: String
    public let key: String
    public let localValue: String
    public let incomingValue: String

    public init(key: String, localValue: String, incomingValue: String) {
        self.id = key
        self.key = key
        self.localValue = localValue
        self.incomingValue = incomingValue
    }
}

public struct MToolMergePreview: Sendable, Equatable {
    public let totalIncoming: Int
    public let newKeysCount: Int
    public let conflictKeysCount: Int
    public let identicalKeysCount: Int
    public let sampleConflicts: [MToolConflictSample]

    public init(
        totalIncoming: Int,
        newKeysCount: Int,
        conflictKeysCount: Int,
        identicalKeysCount: Int,
        sampleConflicts: [MToolConflictSample]
    ) {
        self.totalIncoming = totalIncoming
        self.newKeysCount = newKeysCount
        self.conflictKeysCount = conflictKeysCount
        self.identicalKeysCount = identicalKeysCount
        self.sampleConflicts = sampleConflicts
    }
}

public struct MToolMergeResult: Sendable, Equatable {
    public let addedCount: Int
    public let overwrittenCount: Int
    public let skippedConflictCount: Int
    public let totalCountAfter: Int

    public init(addedCount: Int, overwrittenCount: Int, skippedConflictCount: Int, totalCountAfter: Int) {
        self.addedCount = addedCount
        self.overwrittenCount = overwrittenCount
        self.skippedConflictCount = skippedConflictCount
        self.totalCountAfter = totalCountAfter
    }
}

/// Loads, queries, records untranslated strings, and exports MTool-compatible `ManualTransFile.json` dictionaries.
public actor MToolDictionary {
    private var entries: [String: String] = [:]
    private var untranslatedSeen: Set<String> = []

    public init(entries: [String: String] = [:]) {
        self.entries = entries
    }

    public var count: Int {
        entries.count
    }

    public var untranslatedCount: Int {
        untranslatedSeen.count
    }

    public func load(from url: URL) throws {
        let data = try Data(contentsOf: url)
        let decoded = try JSONDecoder().decode([String: String].self, from: data)
        self.entries = decoded
    }

    public func merge(entries newEntries: [String: String]) {
        for (k, v) in newEntries where !v.isEmpty {
            entries[k] = v
            untranslatedSeen.remove(k)
        }
    }

    public func previewMerge(incoming: [String: String]) -> MToolMergePreview {
        var newKeys = 0
        var conflicts = 0
        var identical = 0
        var samples: [MToolConflictSample] = []

        for key in incoming.keys.sorted() {
            guard let incomingVal = incoming[key], !incomingVal.isEmpty else { continue }
            if let localVal = entries[key], !localVal.isEmpty {
                if localVal == incomingVal {
                    identical += 1
                } else {
                    conflicts += 1
                    if samples.count < 5 {
                        samples.append(MToolConflictSample(key: key, localValue: localVal, incomingValue: incomingVal))
                    }
                }
            } else {
                newKeys += 1
            }
        }

        return MToolMergePreview(
            totalIncoming: newKeys + conflicts + identical,
            newKeysCount: newKeys,
            conflictKeysCount: conflicts,
            identicalKeysCount: identical,
            sampleConflicts: samples
        )
    }

    @discardableResult
    public func applyMerge(incoming: [String: String], strategy: MToolMergeStrategy) -> MToolMergeResult {
        var added = 0
        var overwritten = 0
        var skipped = 0

        for (k, v) in incoming where !v.isEmpty {
            if let local = entries[k], !local.isEmpty {
                if local == v {
                    untranslatedSeen.remove(k)
                    continue
                }
                switch strategy {
                case .fillMissingOnly:
                    skipped += 1
                case .overwriteExisting:
                    entries[k] = v
                    overwritten += 1
                    untranslatedSeen.remove(k)
                }
            } else {
                entries[k] = v
                added += 1
                untranslatedSeen.remove(k)
            }
        }

        return MToolMergeResult(
            addedCount: added,
            overwrittenCount: overwritten,
            skippedConflictCount: skipped,
            totalCountAfter: entries.count
        )
    }

    /// Merges a community/patch `ManualTransFile.json` into the active dictionary and returns how many keys were added or updated.
    @discardableResult
    public func mergeFromFile(at url: URL, overwriteExisting: Bool = false) throws -> Int {
        let data = try Data(contentsOf: url)
        let decoded = try JSONDecoder().decode([String: String].self, from: data)
        var changedCount = 0
        for (k, v) in decoded where !v.isEmpty {
            if overwriteExisting || (entries[k]?.isEmpty ?? true) {
                if entries[k] != v {
                    entries[k] = v
                    changedCount += 1
                }
                untranslatedSeen.remove(k)
            }
        }
        return changedCount
    }

    public func lookup(_ source: String) -> String? {
        let trimmed = source.trimmingCharacters(in: .whitespacesAndNewlines)
        if let exact = entries[source], !exact.isEmpty {
            return exact
        }
        if let trimmedHit = entries[trimmed], !trimmedHit.isEmpty {
            return trimmedHit
        }
        if !trimmed.isEmpty {
            untranslatedSeen.insert(trimmed)
        }
        return nil
    }

    public func allEntries() -> [String: String] {
        entries
    }

    public func pendingUntranslatedEntries() -> [String] {
        untranslatedSeen.sorted()
    }

    public func exportJSONData(includePendingUntranslated: Bool = true) throws -> Data {
        var combined = entries
        if includePendingUntranslated {
            for key in untranslatedSeen where combined[key] == nil {
                combined[key] = ""
            }
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(combined)
    }

    public func save(to url: URL, includePendingUntranslated: Bool = true) throws {
        let data = try exportJSONData(includePendingUntranslated: includePendingUntranslated)
        try data.write(to: url, options: .atomic)
    }
}
