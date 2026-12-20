import Foundation

public struct SaveSnapshot: Identifiable, Codable, Sendable, Hashable {
    public let id: String
    public var label: String
    public let createdAt: Date
    public let fileCount: Int
    public let sizeBytes: Int64
    public let folderName: String

    public init(
        id: String = UUID().uuidString,
        label: String,
        createdAt: Date = Date(),
        fileCount: Int,
        sizeBytes: Int64,
        folderName: String
    ) {
        self.id = id
        self.label = label
        self.createdAt = createdAt
        self.fileCount = fileCount
        self.sizeBytes = sizeBytes
        self.folderName = folderName
    }

    public var formattedSize: String {
        if sizeBytes == 0 {
            return "0 B"
        }
        if sizeBytes < 1024 {
            return "< 1 KB"
        }
        return RuntimeStorageManager.formatBytes(sizeBytes)
    }

    public func localizedFileCount(_ lang: AppLanguage) -> String {
        if L10n.isEnglish(lang) {
            return fileCount == 1 ? "1 file" : "\(fileCount) files"
        }
        return "\(fileCount) 个文件"
    }

    public func localizedLabel(_ lang: AppLanguage) -> String {
        switch label {
        case "Pre-Trainer Auto Backup", "修改器修改前自动快照":
            return L10n.t("修改器修改前自动快照", "Pre-Trainer Auto Backup", lang)
        case "Auto-backup before restore", "还原前自动备份":
            return L10n.t("还原前自动备份", "Auto-backup before restore", lang)
        case "Auto-backup before archive import", "导入归档前自动备份":
            return L10n.t("导入归档前自动备份", "Auto-backup before archive import", lang)
        case "Snapshot", "存档快照":
            return L10n.t("存档快照", "Snapshot", lang)
        default:
            return label
        }
    }

    public func formattedCreatedAt(_ lang: AppLanguage) -> String {
        let locale = Locale(identifier: L10n.isEnglish(lang) ? "en_US" : "zh_CN")
        return createdAt.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, locale: locale))
    }
}

public enum SaveSnapshotError: LocalizedError, Sendable {
    case snapshotMissing(String)
    case emptySaveDirectory

    public var errorDescription: String? {
        switch self {
        case .snapshotMissing(let name):
            return "Snapshot payload missing for \"\(name)\"."
        case .emptySaveDirectory:
            return "No save files exist yet to snapshot."
        }
    }
}

public struct SaveSnapshotManager: Sendable {
    public static let snapshotsFolderName = ".haku_snapshots"

    public init() {}

    public func snapshotsRootURL(in saveDirectory: URL) -> URL {
        saveDirectory.appendingPathComponent(Self.snapshotsFolderName, isDirectory: true)
    }

    public func listSnapshots(in saveDirectory: URL) -> [SaveSnapshot] {
        let root = snapshotsRootURL(in: saveDirectory)
        let fm = FileManager.default
        guard let children = try? fm.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        var results: [SaveSnapshot] = []
        for dir in children {
            let metaURL = dir.appendingPathComponent("snapshot.json")
            if let data = try? Data(contentsOf: metaURL),
               let snapshot = try? decoder.decode(SaveSnapshot.self, from: data) {
                results.append(snapshot)
            }
        }
        return results.sorted { $0.createdAt > $1.createdAt }
    }

    @discardableResult
    public func createSnapshot(in saveDirectory: URL, label: String, allowEmpty: Bool = true) throws -> SaveSnapshot {
        let fm = FileManager.default
        try fm.createDirectory(at: saveDirectory, withIntermediateDirectories: true)

        let sourceEntries = try saveEntries(in: saveDirectory)
        if !allowEmpty && sourceEntries.isEmpty {
            throw SaveSnapshotError.emptySaveDirectory
        }

        let folderName = "snap-\(Int(Date().timeIntervalSince1970))-\(UUID().uuidString.prefix(6))"
        let snapDir = snapshotsRootURL(in: saveDirectory).appendingPathComponent(folderName, isDirectory: true)
        let payloadDir = snapDir.appendingPathComponent("payload", isDirectory: true)
        try fm.createDirectory(at: payloadDir, withIntermediateDirectories: true)

        var fileCount = 0
        var totalBytes: Int64 = 0

        for item in sourceEntries {
            let dest = payloadDir.appendingPathComponent(item.lastPathComponent)
            try fm.copyItem(at: item, to: dest)
            let stats = countFilesAndBytes(at: dest)
            fileCount += stats.files
            totalBytes += stats.bytes
        }

        let cleanLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
        let snapshot = SaveSnapshot(
            label: cleanLabel.isEmpty ? "Snapshot" : cleanLabel,
            createdAt: Date(),
            fileCount: fileCount,
            sizeBytes: totalBytes,
            folderName: folderName
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(snapshot)
        try data.write(to: snapDir.appendingPathComponent("snapshot.json"), options: .atomic)
        return snapshot
    }

    public func restoreSnapshot(_ snapshot: SaveSnapshot, into saveDirectory: URL) throws {
        let fm = FileManager.default
        let payloadDir = snapshotsRootURL(in: saveDirectory)
            .appendingPathComponent(snapshot.folderName, isDirectory: true)
            .appendingPathComponent("payload", isDirectory: true)

        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: payloadDir.path, isDirectory: &isDir), isDir.boolValue else {
            throw SaveSnapshotError.snapshotMissing(snapshot.label)
        }

        let existing = try saveEntries(in: saveDirectory)
        if !existing.isEmpty {
            _ = try? createSnapshot(in: saveDirectory, label: "Auto-backup before restore")
        }

        for item in try saveEntries(in: saveDirectory) {
            try fm.removeItem(at: item)
        }

        let payloadItems = try fm.contentsOfDirectory(at: payloadDir, includingPropertiesForKeys: nil, options: [])
        for item in payloadItems {
            let dest = saveDirectory.appendingPathComponent(item.lastPathComponent)
            try fm.copyItem(at: item, to: dest)
        }
    }

    public func deleteSnapshot(_ snapshot: SaveSnapshot, in saveDirectory: URL) throws {
        let snapDir = snapshotsRootURL(in: saveDirectory)
            .appendingPathComponent(snapshot.folderName, isDirectory: true)
        if FileManager.default.fileExists(atPath: snapDir.path) {
            try FileManager.default.removeItem(at: snapDir)
        }
    }

    private func saveEntries(in saveDirectory: URL) throws -> [URL] {
        let fm = FileManager.default
        guard fm.fileExists(atPath: saveDirectory.path) else { return [] }
        let items = try fm.contentsOfDirectory(at: saveDirectory, includingPropertiesForKeys: nil, options: [])
        return items.filter { $0.lastPathComponent != Self.snapshotsFolderName && $0.lastPathComponent != ".DS_Store" }
    }

    private func countFilesAndBytes(at url: URL) -> (files: Int, bytes: Int64) {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { return (0, 0) }
        if !isDir.boolValue {
            let size = (try? fm.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.int64Value ?? 0
            return (1, size)
        }
        guard let enumr = fm.enumerator(
            at: url,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
            options: []
        ) else {
            return (0, 0)
        }
        var files = 0
        var bytes: Int64 = 0
        for case let fileURL as URL in enumr {
            if let values = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
               values.isRegularFile == true {
                files += 1
                bytes += Int64(values.fileSize ?? 0)
            }
        }
        return (files, bytes)
    }
}
