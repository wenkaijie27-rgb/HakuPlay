import Foundation

public struct RuntimeManifest: Codable, Sendable, Hashable {
    public let backend: RuntimeBackend
    public let version: String
    public let assetName: String
    public let downloadURL: String
    public let architecture: String
    public let installedAt: Date
    public let diskSizeBytes: Int64?

    public init(
        backend: RuntimeBackend,
        version: String,
        assetName: String,
        downloadURL: String,
        architecture: String,
        installedAt: Date = Date(),
        diskSizeBytes: Int64? = nil
    ) {
        self.backend = backend
        self.version = version
        self.assetName = assetName
        self.downloadURL = downloadURL
        self.architecture = architecture
        self.installedAt = installedAt
        self.diskSizeBytes = diskSizeBytes
    }
}

public struct RuntimeUninstallResult: Sendable, Hashable {
    public let backend: RuntimeBackend
    public let reclaimedBytes: Int64
    public let movedToTrash: Bool

    public var formattedReclaimedSize: String {
        RuntimeStorageManager.formatBytes(reclaimedBytes)
    }

    public init(backend: RuntimeBackend, reclaimedBytes: Int64, movedToTrash: Bool) {
        self.backend = backend
        self.reclaimedBytes = reclaimedBytes
        self.movedToTrash = movedToTrash
    }
}

public enum RuntimeStorageError: LocalizedError, Sendable {
    case notManagedByHakuPlay(RuntimeBackend)
    case unsafePathOutsideRuntimesRoot(String)
    case notFound(RuntimeBackend)

    public var errorDescription: String? {
        switch self {
        case .notManagedByHakuPlay(let b):
            return "\(b.displayName) is externally installed and cannot be uninstalled by \(PlayfolioBrand.name)."
        case .unsafePathOutsideRuntimesRoot(let path):
            return "Blocked unsafe deletion outside managed runtimes directory: \(path)"
        case .notFound(let b):
            return "No managed files found for \(b.displayName)."
        }
    }
}

public struct RuntimeStorageManager: Sendable {
    public static let manifestFilename = "runtime_manifest.json"
    public let runtimesRootURL: URL

    public init(runtimesRootURL: URL? = nil) {
        if let runtimesRootURL {
            self.runtimesRootURL = runtimesRootURL.standardizedFileURL
        } else {
            self.runtimesRootURL = SaveManager().runtimesRootURL.standardizedFileURL
        }
    }

    public var installLogURL: URL {
        runtimesRootURL
            .deletingLastPathComponent()
            .appendingPathComponent("Logs", isDirectory: true)
            .appendingPathComponent("runtime_installer.log")
    }

    public func appendInstallLog(_ line: String) {
        let fm = FileManager.default
        let logDir = installLogURL.deletingLastPathComponent()
        try? fm.createDirectory(at: logDir, withIntermediateDirectories: true)
        let entry = "[\(Date().ISO8601Format())] \(line)\n"
        guard let data = entry.data(using: .utf8) else { return }
        if fm.fileExists(atPath: installLogURL.path),
           let handle = try? FileHandle(forWritingTo: installLogURL) {
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
            try? handle.close()
        } else {
            try? data.write(to: installLogURL, options: .atomic)
        }
    }

    public func managedDirectory(for backend: RuntimeBackend) -> URL {
        runtimesRootURL.appendingPathComponent(backend.rawValue, isDirectory: true).standardizedFileURL
    }

    public func manifestURL(for backend: RuntimeBackend) -> URL {
        managedDirectory(for: backend).appendingPathComponent(Self.manifestFilename)
    }

    public func writeManifest(_ manifest: RuntimeManifest, into directory: URL? = nil) throws {
        let dir = (directory ?? managedDirectory(for: manifest.backend)).standardizedFileURL
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(manifest)
        try data.write(to: dir.appendingPathComponent(Self.manifestFilename), options: .atomic)
    }

    public func readManifest(for backend: RuntimeBackend) -> RuntimeManifest? {
        let url = manifestURL(for: backend)
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(RuntimeManifest.self, from: data)
    }

    /// Repairs missing POSIX executable permissions (`0755`) inside extracted `.app` bundles (`Contents/MacOS/*`,
    /// `Contents/Resources/wine/bin/*`, nested Helpers, `renpy.sh`, Python binaries, and standalone executables).
    public func repairExecutablePermissions(in directory: URL) {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: directory,
            includingPropertiesForKeys: [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey],
            options: []
        ) else {
            return
        }

        let skippedDirSuffixes = [
            "/Resources/wine/share",
            "/Resources/wine/lib",
            "/Resources/wine/include",
            "/wswine.bundle/share",
            "/wswine.bundle/lib",
            "/wswine.bundle/include"
        ]
        let skippedLeafDirs: Set<String> = ["doc", "docs", "node_modules"]

        for case let itemURL as URL in enumerator {
            guard let values = try? itemURL.resourceValues(forKeys: [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey]),
                  values.isSymbolicLink != true else {
                continue
            }

            let path = itemURL.path
            let name = itemURL.lastPathComponent
            let lowerName = name.lowercased()

            if values.isDirectory == true {
                if skippedLeafDirs.contains(lowerName)
                    || path.hasSuffix("/renpy/common")
                    || skippedDirSuffixes.contains(where: { path.hasSuffix($0) }) {
                    enumerator.skipDescendants()
                    continue
                }

                // Info.plist CFBundleExecutable explicit target
                if itemURL.pathExtension.lowercased() == "app" {
                    let infoPlist = itemURL.appendingPathComponent("Contents/Info.plist")
                    if let plistData = try? Data(contentsOf: infoPlist),
                       let dict = try? PropertyListSerialization.propertyList(from: plistData, format: nil) as? [String: Any],
                       let cfExe = dict["CFBundleExecutable"] as? String,
                       !cfExe.isEmpty {
                        let exeURL = itemURL.appendingPathComponent("Contents/MacOS").appendingPathComponent(cfExe)
                        if fm.fileExists(atPath: exeURL.path) {
                            ensureExecutableBit(at: exeURL, fm: fm)
                        }
                    }
                }
                continue
            }

            guard values.isRegularFile == true else { continue }
            let parentName = itemURL.deletingLastPathComponent().lastPathComponent
            let parentLower = parentName.lowercased()

            // 1. Inside any *.app/Contents/MacOS/<binary>, */wine/bin/<binary>, or */wswine.bundle/bin/<binary>
            if parentName == "MacOS" || path.contains("/wine/bin/") || path.contains("/wswine.bundle/bin/") {
                ensureExecutableBit(at: itemURL, fm: fm)
                continue
            }

            // 2. Shell scripts or Ren'Py / Python / known standalone binaries
            let isKnownExecName = lowerName == "renpy.sh"
                || lowerName == "onsyuri"
                || lowerName == "ruffle"
                || lowerName == "ruffle_desktop"
                || lowerName == "krkrsdl2"
                || lowerName == "mkxp-z"
                || lowerName == "wine"
                || lowerName == "wine64"
                || lowerName == "wine32on64"
                || lowerName == "wine32on64-preloader"
                || lowerName == "wine-preloader"
                || lowerName == "wine64-preloader"
                || lowerName == "wineserver"
                || lowerName == "wineboot"
                || (parentLower == "bin" && !lowerName.contains("."))
                || (path.contains("/lib/py") && (lowerName == "python" || lowerName == "python3" || lowerName == "renpy"))
            if isKnownExecName {
                ensureExecutableBit(at: itemURL, fm: fm)
            }
        }
    }

    public func repairAllManagedRuntimes() {
        let fm = FileManager.default
        guard fm.fileExists(atPath: runtimesRootURL.path),
              let dirs = try? fm.contentsOfDirectory(at: runtimesRootURL, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else {
            return
        }
        for dir in dirs {
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: dir.path, isDirectory: &isDir), isDir.boolValue {
                repairExecutablePermissions(in: dir)
            }
        }
    }

    private func ensureExecutableBit(at url: URL, fm: FileManager) {
        guard !fm.isExecutableFile(atPath: url.path) else { return }
        if let attrs = try? fm.attributesOfItem(atPath: url.path),
           let current = attrs[.posixPermissions] as? NSNumber {
            let updated = current.uint16Value | 0o755
            try? fm.setAttributes([.posixPermissions: NSNumber(value: updated)], ofItemAtPath: url.path)
        } else {
            try? fm.setAttributes([.posixPermissions: NSNumber(value: UInt16(0o755))], ofItemAtPath: url.path)
        }
    }

    public func directorySizeBytes(at url: URL) -> Int64 {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { return 0 }
        if !isDir.boolValue {
            let attrs = try? fm.attributesOfItem(atPath: url.path)
            return (attrs?[.size] as? NSNumber)?.int64Value ?? 0
        }
        guard let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey],
            options: []
        ) else {
            return 0
        }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let values = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]),
               values.isSymbolicLink != true,
               values.isRegularFile == true,
               let size = values.fileSize {
                total += Int64(size)
            }
        }
        return total
    }

    public func totalManagedSizeBytes() -> Int64 {
        guard FileManager.default.fileExists(atPath: runtimesRootURL.path),
              let entries = try? FileManager.default.contentsOfDirectory(at: runtimesRootURL, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else {
            return 0
        }
        var total: Int64 = 0
        for entry in entries where !entry.lastPathComponent.hasPrefix(".") {
            total += directorySizeBytes(at: entry)
        }
        return total
    }

    public func revealURL(for resolved: ResolvedRuntime) -> URL? {
        if let exe = resolved.executableURL {
            var cursor = exe.standardizedFileURL
            for _ in 0..<4 {
                if cursor.pathExtension.lowercased() == "app" {
                    return cursor
                }
                let parent = cursor.deletingLastPathComponent()
                if parent.path == cursor.path { break }
                cursor = parent
            }
            return exe
        }
        let managed = managedDirectory(for: resolved.descriptor.id)
        if FileManager.default.fileExists(atPath: managed.path) {
            return managed
        }
        return nil
    }

    public func uninstall(backend: RuntimeBackend, moveToTrash: Bool) throws -> RuntimeUninstallResult {
        let targetDir = managedDirectory(for: backend)
        let rootPath = runtimesRootURL.standardizedFileURL.path
        guard targetDir.path.hasPrefix(rootPath + "/"), targetDir.path != rootPath else {
            throw RuntimeStorageError.unsafePathOutsideRuntimesRoot(targetDir.path)
        }

        let fm = FileManager.default
        guard fm.fileExists(atPath: targetDir.path) else {
            throw RuntimeStorageError.notFound(backend)
        }

        let size = directorySizeBytes(at: targetDir)
        if moveToTrash {
            try fm.trashItem(at: targetDir, resultingItemURL: nil)
        } else {
            try fm.removeItem(at: targetDir)
        }
        return RuntimeUninstallResult(backend: backend, reclaimedBytes: size, movedToTrash: moveToTrash)
    }

    public static func formatBytes(_ bytes: Int64) -> String {
        if bytes <= 0 { return "0 MB" }
        let mb = Double(bytes) / 1_048_576.0
        if mb >= 1024.0 {
            return String(format: "%.2f GB", mb / 1024.0)
        }
        if mb < 0.1 {
            return String(format: "%.0f KB", Double(bytes) / 1024.0)
        }
        return String(format: "%.1f MB", mb)
    }
}
