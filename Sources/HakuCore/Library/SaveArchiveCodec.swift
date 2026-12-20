import Foundation

public struct SaveArchiveManifest: Codable, Sendable, Equatable {
    public var formatVersion: Int
    public var appVersion: String
    public var exportedAt: Date
    public var gameID: UUID
    public var gameTitle: String
    public var engine: GameEngine
    public var includesSnapshots: Bool
    public var saveFileCount: Int
    public var snapshotCount: Int
    public var totalBytes: Int64

    public init(
        formatVersion: Int = 1,
        appVersion: String,
        exportedAt: Date = Date(),
        gameID: UUID,
        gameTitle: String,
        engine: GameEngine,
        includesSnapshots: Bool,
        saveFileCount: Int,
        snapshotCount: Int,
        totalBytes: Int64
    ) {
        self.formatVersion = formatVersion
        self.appVersion = appVersion
        self.exportedAt = exportedAt
        self.gameID = gameID
        self.gameTitle = gameTitle
        self.engine = engine
        self.includesSnapshots = includesSnapshots
        self.saveFileCount = saveFileCount
        self.snapshotCount = snapshotCount
        self.totalBytes = totalBytes
    }
}

public enum SaveArchiveImportMode: String, CaseIterable, Identifiable, Sendable {
    case replaceCurrentSaves
    case importAsSnapshotOnly

    public var id: String { rawValue }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .replaceCurrentSaves:
            return L10n.t("替换当前存档（导入前自动备份现有存档）", "Replace current saves (auto-backup first)", lang)
        case .importAsSnapshotOnly:
            return L10n.t("仅导入为新快照（不改动当前存档）", "Import as new snapshot only (keep current saves)", lang)
        }
    }

    public func localizedDescription(_ lang: AppLanguage) -> String {
        switch self {
        case .replaceCurrentSaves:
            return L10n.t("先为当前存档创建安全备份快照，再写入归档中的存档，并无损合并归档内的历史快照。", "Creates a safety snapshot of current saves first, replaces live saves, and merges non-conflicting snapshots.", lang)
        case .importAsSnapshotOnly:
            return L10n.t("保持当前正在使用的存档不变，将归档内容保存为一条可随时还原的新快照。", "Keeps live saves untouched and stores the archived saves as a new restorable snapshot.", lang)
        }
    }
}

public struct SaveArchiveInspection: Sendable, Equatable {
    public let archiveURL: URL
    public let manifest: SaveArchiveManifest
    public let matchesTargetGameID: Bool
    public let matchesTargetEngine: Bool
    public let actualSaveFileCount: Int
    public let actualSnapshotCount: Int

    public init(
        archiveURL: URL,
        manifest: SaveArchiveManifest,
        matchesTargetGameID: Bool,
        matchesTargetEngine: Bool,
        actualSaveFileCount: Int,
        actualSnapshotCount: Int
    ) {
        self.archiveURL = archiveURL
        self.manifest = manifest
        self.matchesTargetGameID = matchesTargetGameID
        self.matchesTargetEngine = matchesTargetEngine
        self.actualSaveFileCount = actualSaveFileCount
        self.actualSnapshotCount = actualSnapshotCount
    }
}

public struct SaveArchiveImportResult: Sendable, Equatable {
    public let mode: SaveArchiveImportMode
    public let importedSaveFiles: Int
    public let importedSnapshots: Int
    public let createdSafetyBackupLabel: String?
    public let importedAsSnapshotLabel: String?

    public init(
        mode: SaveArchiveImportMode,
        importedSaveFiles: Int,
        importedSnapshots: Int,
        createdSafetyBackupLabel: String?,
        importedAsSnapshotLabel: String?
    ) {
        self.mode = mode
        self.importedSaveFiles = importedSaveFiles
        self.importedSnapshots = importedSnapshots
        self.createdSafetyBackupLabel = createdSafetyBackupLabel
        self.importedAsSnapshotLabel = importedAsSnapshotLabel
    }
}

public enum SaveArchiveError: LocalizedError, Sendable, Equatable {
    case archiveToolFailed(String)
    case invalidArchive(String)
    case unsafeSymlinkOrPath(String)
    case emptyArchive

    public var errorDescription: String? {
        switch self {
        case .archiveToolFailed(let detail):
            return "Archive operation failed: \(detail)"
        case .invalidArchive(let detail):
            return "Invalid save archive: \(detail)"
        case .unsafeSymlinkOrPath(let path):
            return "Rejected unsafe symlink or path in save archive: \(path)"
        case .emptyArchive:
            return "No save files or snapshots exist yet to export."
        }
    }
}

public struct SaveArchiveCodec: Sendable {
    public static let fileExtension = "playfolio-save.zip"
    private static let dittoPath = "/usr/bin/ditto"

    public init() {}

    @discardableResult
    public func exportArchive(
        from saveDirectory: URL,
        game: GameEntry,
        appVersion: String,
        includeSnapshots: Bool = true,
        to destinationURL: URL
    ) throws -> SaveArchiveManifest {
        let fm = FileManager.default
        let standardizedSaveRoot = saveDirectory.standardizedFileURL.resolvingSymlinksInPath()
        let stagingDir = fm.temporaryDirectory.appendingPathComponent("PlayfolioSaveExport-\(UUID().uuidString)", isDirectory: true)
        let stagingSavesDir = stagingDir.appendingPathComponent("saves", isDirectory: true)
        let stagingSnapshotsDir = stagingDir.appendingPathComponent("snapshots", isDirectory: true)
        try fm.createDirectory(at: stagingSavesDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: stagingDir) }

        var saveFileCount = 0
        var totalBytes: Int64 = 0

        if fm.fileExists(atPath: saveDirectory.path) {
            let entries = try fm.contentsOfDirectory(at: saveDirectory, includingPropertiesForKeys: nil, options: [])
                .filter { $0.lastPathComponent != SaveSnapshotManager.snapshotsFolderName && $0.lastPathComponent != ".DS_Store" }
            for item in entries {
                if isSymlinkEscaping(item, root: standardizedSaveRoot, fm: fm) {
                    continue
                }
                let dst = stagingSavesDir.appendingPathComponent(item.lastPathComponent)
                try copyRegularTree(from: item, to: dst, root: standardizedSaveRoot, fm: fm)
                let stats = countFilesAndBytes(at: dst, fm: fm)
                saveFileCount += stats.files
                totalBytes += stats.bytes
            }
        }

        var snapshotCount = 0
        if includeSnapshots {
            let snapRoot = saveDirectory.appendingPathComponent(SaveSnapshotManager.snapshotsFolderName, isDirectory: true)
            if fm.fileExists(atPath: snapRoot.path) {
                let snapChildren = try fm.contentsOfDirectory(at: snapRoot, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
                if !snapChildren.isEmpty {
                    try fm.createDirectory(at: stagingSnapshotsDir, withIntermediateDirectories: true)
                }
                for child in snapChildren {
                    guard !isSymlinkEscaping(child, root: standardizedSaveRoot, fm: fm) else { continue }
                    let metaURL = child.appendingPathComponent("snapshot.json")
                    guard fm.fileExists(atPath: metaURL.path) else { continue }
                    let dst = stagingSnapshotsDir.appendingPathComponent(child.lastPathComponent)
                    try copyRegularTree(from: child, to: dst, root: standardizedSaveRoot, fm: fm)
                    let stats = countFilesAndBytes(at: dst, fm: fm)
                    totalBytes += stats.bytes
                    snapshotCount += 1
                }
            }
        }

        guard saveFileCount > 0 || snapshotCount > 0 else {
            throw SaveArchiveError.emptyArchive
        }

        let manifest = SaveArchiveManifest(
            formatVersion: 1,
            appVersion: appVersion,
            exportedAt: Date(),
            gameID: game.id,
            gameTitle: game.displayTitle,
            engine: game.engine,
            includesSnapshots: includeSnapshots,
            saveFileCount: saveFileCount,
            snapshotCount: snapshotCount,
            totalBytes: totalBytes
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let manifestData = try encoder.encode(manifest)
        try manifestData.write(to: stagingDir.appendingPathComponent("manifest.json"), options: .atomic)

        let tempZip = fm.temporaryDirectory.appendingPathComponent("PlayfolioSaveZip-\(UUID().uuidString).zip")
        defer { try? fm.removeItem(at: tempZip) }
        try runDitto(arguments: ["-c", "-k", "--norsrc", stagingDir.path, tempZip.path])

        let parent = destinationURL.deletingLastPathComponent()
        try fm.createDirectory(at: parent, withIntermediateDirectories: true)
        if fm.fileExists(atPath: destinationURL.path) {
            _ = try fm.replaceItemAt(destinationURL, withItemAt: tempZip)
        } else {
            try fm.moveItem(at: tempZip, to: destinationURL)
        }

        return manifest
    }

    public func inspectArchive(at archiveURL: URL, targetGame: GameEntry? = nil) throws -> SaveArchiveInspection {
        let fm = FileManager.default
        let stagingDir = fm.temporaryDirectory.appendingPathComponent("PlayfolioSaveInspect-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: stagingDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: stagingDir) }

        try extractAndValidate(archiveURL: archiveURL, into: stagingDir, fm: fm)
        let manifest = try loadManifest(from: stagingDir)
        let savesDir = stagingDir.appendingPathComponent("saves", isDirectory: true)
        let snapshotsDir = stagingDir.appendingPathComponent("snapshots", isDirectory: true)
        let actualSaveFiles = fm.fileExists(atPath: savesDir.path) ? countFilesAndBytes(at: savesDir, fm: fm).files : 0
        let actualSnapshots: Int = {
            guard fm.fileExists(atPath: snapshotsDir.path),
                  let items = try? fm.contentsOfDirectory(at: snapshotsDir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else {
                return 0
            }
            return items.filter { fm.fileExists(atPath: $0.appendingPathComponent("snapshot.json").path) }.count
        }()

        return SaveArchiveInspection(
            archiveURL: archiveURL,
            manifest: manifest,
            matchesTargetGameID: targetGame.map { $0.id == manifest.gameID } ?? false,
            matchesTargetEngine: targetGame.map { $0.engine == manifest.engine } ?? false,
            actualSaveFileCount: actualSaveFiles,
            actualSnapshotCount: actualSnapshots
        )
    }

    @discardableResult
    public func importArchive(
        at archiveURL: URL,
        into saveDirectory: URL,
        mode: SaveArchiveImportMode,
        snapshotManager: SaveSnapshotManager = SaveSnapshotManager()
    ) throws -> SaveArchiveImportResult {
        let fm = FileManager.default
        let stagingDir = fm.temporaryDirectory.appendingPathComponent("PlayfolioSaveImport-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: stagingDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: stagingDir) }

        try extractAndValidate(archiveURL: archiveURL, into: stagingDir, fm: fm)
        let manifest = try loadManifest(from: stagingDir)
        try fm.createDirectory(at: saveDirectory, withIntermediateDirectories: true)

        let savesDir = stagingDir.appendingPathComponent("saves", isDirectory: true)
        let stagedSaveItems = (try? fm.contentsOfDirectory(at: savesDir, includingPropertiesForKeys: nil, options: [])) ?? []
        let snapshotsDir = stagingDir.appendingPathComponent("snapshots", isDirectory: true)
        let stagedSnapItems = (try? fm.contentsOfDirectory(at: snapshotsDir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []

        var createdSafetyBackupLabel: String?
        var importedAsSnapshotLabel: String?
        var importedSaveFiles = 0

        switch mode {
        case .replaceCurrentSaves:
            let existingLive = try liveSaveEntries(in: saveDirectory, fm: fm)
            if !existingLive.isEmpty {
                let backupLabel = "Auto-backup before archive import"
                _ = try snapshotManager.createSnapshot(in: saveDirectory, label: backupLabel)
                createdSafetyBackupLabel = backupLabel
            }
            for item in existingLive {
                try fm.removeItem(at: item)
            }
            for item in stagedSaveItems {
                let dst = saveDirectory.appendingPathComponent(item.lastPathComponent)
                try fm.copyItem(at: item, to: dst)
                importedSaveFiles += countFilesAndBytes(at: dst, fm: fm).files
            }

        case .importAsSnapshotOnly:
            let label = "Imported: \(manifest.gameTitle)"
            let folderName = "snap-\(Int(Date().timeIntervalSince1970))-\(UUID().uuidString.prefix(6))"
            let snapDir = snapshotManager.snapshotsRootURL(in: saveDirectory).appendingPathComponent(folderName, isDirectory: true)
            let payloadDir = snapDir.appendingPathComponent("payload", isDirectory: true)
            try fm.createDirectory(at: payloadDir, withIntermediateDirectories: true)
            var totalBytes: Int64 = 0
            for item in stagedSaveItems {
                let dst = payloadDir.appendingPathComponent(item.lastPathComponent)
                try fm.copyItem(at: item, to: dst)
                let stats = countFilesAndBytes(at: dst, fm: fm)
                importedSaveFiles += stats.files
                totalBytes += stats.bytes
            }
            let snapshot = SaveSnapshot(
                label: label,
                createdAt: Date(),
                fileCount: importedSaveFiles,
                sizeBytes: totalBytes,
                folderName: folderName
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(snapshot)
            try data.write(to: snapDir.appendingPathComponent("snapshot.json"), options: .atomic)
            importedAsSnapshotLabel = label
        }

        // Merge non-conflicting archived snapshot folders (never delete existing local snapshots)
        var importedSnapshots = 0
        if !stagedSnapItems.isEmpty {
            let localSnapRoot = snapshotManager.snapshotsRootURL(in: saveDirectory)
            try fm.createDirectory(at: localSnapRoot, withIntermediateDirectories: true)
            for snapFolder in stagedSnapItems {
                let folderName = snapFolder.lastPathComponent
                guard !folderName.contains("/"), folderName != "..", folderName != ".",
                      fm.fileExists(atPath: snapFolder.appendingPathComponent("snapshot.json").path) else {
                    continue
                }
                let dst = localSnapRoot.appendingPathComponent(folderName, isDirectory: true)
                if !fm.fileExists(atPath: dst.path) {
                    try fm.copyItem(at: snapFolder, to: dst)
                    importedSnapshots += 1
                }
            }
        }

        return SaveArchiveImportResult(
            mode: mode,
            importedSaveFiles: importedSaveFiles,
            importedSnapshots: importedSnapshots,
            createdSafetyBackupLabel: createdSafetyBackupLabel,
            importedAsSnapshotLabel: importedAsSnapshotLabel
        )
    }

    // MARK: - Helpers

    private func extractAndValidate(archiveURL: URL, into stagingDir: URL, fm: FileManager) throws {
        guard fm.fileExists(atPath: archiveURL.path) else {
            throw SaveArchiveError.invalidArchive("File does not exist.")
        }
        try runDitto(arguments: ["-x", "-k", archiveURL.path, stagingDir.path])
        let rootResolved = stagingDir.standardizedFileURL.resolvingSymlinksInPath()
        let rootPrefix = rootResolved.path.hasSuffix("/") ? rootResolved.path : rootResolved.path + "/"

        guard let enumerator = fm.enumerator(
            at: stagingDir,
            includingPropertiesForKeys: [.isSymbolicLinkKey],
            options: []
        ) else {
            throw SaveArchiveError.invalidArchive("Unable to enumerate extracted archive.")
        }
        for case let entryURL as URL in enumerator {
            let vals = try? entryURL.resourceValues(forKeys: [.isSymbolicLinkKey])
            if vals?.isSymbolicLink == true {
                throw SaveArchiveError.unsafeSymlinkOrPath(entryURL.lastPathComponent)
            }
            let resolvedPath = entryURL.standardizedFileURL.resolvingSymlinksInPath().path
            if resolvedPath != rootResolved.path && !resolvedPath.hasPrefix(rootPrefix) {
                throw SaveArchiveError.unsafeSymlinkOrPath(entryURL.path)
            }
        }
    }

    private func loadManifest(from stagingDir: URL) throws -> SaveArchiveManifest {
        let manifestURL = stagingDir.appendingPathComponent("manifest.json")
        guard let data = try? Data(contentsOf: manifestURL) else {
            throw SaveArchiveError.invalidArchive("Missing manifest.json.")
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            let manifest = try decoder.decode(SaveArchiveManifest.self, from: data)
            guard manifest.formatVersion >= 1 else {
                throw SaveArchiveError.invalidArchive("Unsupported formatVersion \(manifest.formatVersion).")
            }
            return manifest
        } catch let err as SaveArchiveError {
            throw err
        } catch {
            throw SaveArchiveError.invalidArchive(error.localizedDescription)
        }
    }

    private func runDitto(arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: Self.dittoPath)
        process.arguments = arguments
        let stderrPipe = Pipe()
        process.standardError = stderrPipe
        process.standardOutput = Pipe()
        try process.run()
        process.waitUntilExit()
        if process.terminationStatus != 0 {
            let data = stderrPipe.fileHandleForReading.readDataToEndOfFile()
            let msg = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            throw SaveArchiveError.archiveToolFailed(msg.isEmpty ? "exit code \(process.terminationStatus)" : msg)
        }
    }

    private func liveSaveEntries(in saveDirectory: URL, fm: FileManager) throws -> [URL] {
        guard fm.fileExists(atPath: saveDirectory.path) else { return [] }
        let items = try fm.contentsOfDirectory(at: saveDirectory, includingPropertiesForKeys: nil, options: [])
        return items.filter { $0.lastPathComponent != SaveSnapshotManager.snapshotsFolderName && $0.lastPathComponent != ".DS_Store" }
    }

    private func isSymlinkEscaping(_ url: URL, root: URL, fm: FileManager) -> Bool {
        let vals = try? url.resourceValues(forKeys: [.isSymbolicLinkKey])
        guard vals?.isSymbolicLink == true else { return false }
        let target = url.resolvingSymlinksInPath().standardizedFileURL.path
        let rootPrefix = root.path.hasSuffix("/") ? root.path : root.path + "/"
        return target != root.path && !target.hasPrefix(rootPrefix)
    }

    private func copyRegularTree(from src: URL, to dst: URL, root: URL, fm: FileManager) throws {
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: src.path, isDirectory: &isDir) else { return }
        if !isDir.boolValue {
            if isSymlinkEscaping(src, root: root, fm: fm) { return }
            try fm.copyItem(at: src, to: dst)
            return
        }
        try fm.createDirectory(at: dst, withIntermediateDirectories: true)
        let children = try fm.contentsOfDirectory(at: src, includingPropertiesForKeys: nil, options: [])
        for child in children {
            if child.lastPathComponent == ".DS_Store" { continue }
            if isSymlinkEscaping(child, root: root, fm: fm) { continue }
            try copyRegularTree(from: child, to: dst.appendingPathComponent(child.lastPathComponent), root: root, fm: fm)
        }
    }

    private func countFilesAndBytes(at url: URL, fm: FileManager) -> (files: Int, bytes: Int64) {
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { return (0, 0) }
        if !isDir.boolValue {
            let size = (try? fm.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.int64Value ?? 0
            return (1, size)
        }
        guard let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
            options: []
        ) else {
            return (0, 0)
        }
        var files = 0
        var bytes: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let vals = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
               vals.isRegularFile == true {
                files += 1
                bytes += Int64(vals.fileSize ?? 0)
            }
        }
        return (files, bytes)
    }
}
