import Foundation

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
