import Foundation

public struct MicroWineStatus: Sendable, Hashable {
    public let defaultPrefixReady: Bool
    public let defaultPrefixNeedsUpgrade: Bool
    public let prefixCount: Int
    public let totalPrefixBytes: Int64
    public let dxmtInstalled: Bool
    public let dxmtVersion: String?
    public let dxmtBytes: Int64
    public let wineRuntimeBroken: Bool
    public let hasWine32on64: Bool

    public init(
        defaultPrefixReady: Bool = false,
        defaultPrefixNeedsUpgrade: Bool = false,
        prefixCount: Int = 0,
        totalPrefixBytes: Int64 = 0,
        dxmtInstalled: Bool = false,
        dxmtVersion: String? = nil,
        dxmtBytes: Int64 = 0,
        wineRuntimeBroken: Bool = false,
        hasWine32on64: Bool = false
    ) {
        self.defaultPrefixReady = defaultPrefixReady
        self.defaultPrefixNeedsUpgrade = defaultPrefixNeedsUpgrade
        self.prefixCount = prefixCount
        self.totalPrefixBytes = totalPrefixBytes
        self.dxmtInstalled = dxmtInstalled
        self.dxmtVersion = dxmtVersion
        self.dxmtBytes = dxmtBytes
        self.wineRuntimeBroken = wineRuntimeBroken
        self.hasWine32on64 = hasWine32on64
    }
}

public enum MicroWineError: LocalizedError, Sendable {
    case rosettaRequired
    case prefixResetBlocked(String)
    case dxmtAssetNotFound
    case toolFailed(String)

    public var errorDescription: String? {
        switch self {
        case .rosettaRequired:
            return "Micro-Wine requires Rosetta 2 on Apple Silicon. Run `softwareupdate --install-rosetta` in Terminal and try again."
        case .prefixResetBlocked(let path):
            return "Blocked unsafe prefix deletion outside WinePrefixes root: \(path)"
        case .dxmtAssetNotFound:
            return "Could not find a compatible DXMT macOS release archive on GitHub."
        case .toolFailed(let msg):
            return msg
        }
    }
}

private struct PrefixMarker: Codable {
    let schemaVersion: Int
    let createdAt: Date
    let windowsVersion: String
    let retinaMode: Bool?
    let mouseWarpOverride: String?
}

public struct WinePrefixCandidateSnapshot: Sendable, Equatable {
    public let prefixURL: URL
    public let isShared: Bool
    public let isProvisioned: Bool
    public let saveFileCount: Int
    public let totalSaveBytes: Int64
    public let latestSaveModifiedAt: Date?
    public let appliedWindowsVersion: String?
    public let appliedRetinaMode: Bool?
    public let appliedMouseWarp: String?

    public init(
        prefixURL: URL,
        isShared: Bool,
        isProvisioned: Bool,
        saveFileCount: Int,
        totalSaveBytes: Int64,
        latestSaveModifiedAt: Date?,
        appliedWindowsVersion: String? = nil,
        appliedRetinaMode: Bool? = nil,
        appliedMouseWarp: String? = nil
    ) {
        self.prefixURL = prefixURL
        self.isShared = isShared
        self.isProvisioned = isProvisioned
        self.saveFileCount = saveFileCount
        self.totalSaveBytes = totalSaveBytes
        self.latestSaveModifiedAt = latestSaveModifiedAt
        self.appliedWindowsVersion = appliedWindowsVersion
        self.appliedRetinaMode = appliedRetinaMode
        self.appliedMouseWarp = appliedMouseWarp
    }
}

public enum WinePrefixBindingReason: String, Sendable, Equatable {
    case explicitIsolated
    case existingIsolatedPrefixPinned
    case sameExeNameConflict
    case registryDivergenceIsolation
    case concurrentActiveCollision
    case sharedDefault

    public func localizedDescription(_ lang: AppLanguage) -> String {
        switch self {
        case .explicitIsolated:
            return L10n.t("游戏已配置为独立隔离容器", "Game explicitly uses an isolated per-game prefix", lang)
        case .existingIsolatedPrefixPinned:
            return L10n.t("已锁定既有独立容器，防止切换回共享容器丢失进度", "Pinned to existing isolated prefix to preserve existing progress", lang)
        case .sameExeNameConflict:
            return L10n.t("检测到库中存在同名 .exe，建议独立容器以免 AppDefaults 互相覆盖", "Another game shares the same .exe filename; isolated container avoids AppDefaults collision", lang)
        case .registryDivergenceIsolation:
            return L10n.t("本游戏的 Windows 版本 / Retina / 鼠标设置与全局不同，自动隔离防止污染共享容器", "Per-game Windows/Retina/mouse registry overrides differ from shared defaults; automatically isolated", lang)
        case .concurrentActiveCollision:
            return L10n.t("共享容器当前被其他游戏占用，自动使用独立容器并行运行", "Shared container is currently in use by another running game; isolated for concurrent launch", lang)
        case .sharedDefault:
            return L10n.t("使用共享容器 (default)", "Using shared container (default)", lang)
        }
    }
}

public struct WineContainerInspection: Sendable, Equatable {
    public let resolvedPrefixURL: URL
    public let bindingReason: WinePrefixBindingReason
    public let sharedCandidate: WinePrefixCandidateSnapshot
    public let isolatedCandidate: WinePrefixCandidateSnapshot
    public let hasDualPrefixSaveBranch: Bool
    public let sameExeNameConflicts: [String]
    public let isDirectInputDisabled: Bool
    public let resolvedExeBasename: String?
}

private struct DXMTManifest: Codable {
    let version: String
    let assetName: String
    let downloadURL: String
    let installedAt: Date
}

public struct MicroWineManager: Sendable {
    public static let prefixMarkerFilename = ".haku_prefix_v1.json"
    public static let dxmtManifestFilename = "dxmt_manifest.json"
    public static let currentPrefixSchemaVersion = 3

    public let saveManager: SaveManager
    public let hardware: HardwareProfile

    public init(saveManager: SaveManager = SaveManager(), hardware: HardwareProfile = .current()) {
        self.saveManager = saveManager
        self.hardware = hardware
    }

    public var defaultPrefixURL: URL {
        saveManager.winePrefixesRootURL.appendingPathComponent("default", isDirectory: true).standardizedFileURL
    }

    public var dxmtRootURL: URL {
        saveManager.dxmtRootURL.standardizedFileURL
    }

    public func prefixURL(for game: GameEntry) -> URL {
        let mode = game.wineConfig?.prefixMode ?? .shared
        switch mode {
        case .shared:
            return defaultPrefixURL
        case .isolated:
            return saveManager.winePrefixesRootURL
                .appendingPathComponent("game-\(game.id.uuidString)", isDirectory: true)
                .standardizedFileURL
        }
    }

    public func resolveEffectivePrefixURL(
        for game: GameEntry,
        activePrefixPaths: Set<String>,
        allGames: [GameEntry] = [],
        runtimeDefaults: GlobalRuntimeDefaults = GlobalRuntimeDefaults()
    ) -> URL {
        inspectContainer(
            for: game,
            allGames: allGames,
            activePrefixPaths: activePrefixPaths,
            runtimeDefaults: runtimeDefaults
        ).resolvedPrefixURL
    }

    public func isolatedPrefixURL(for game: GameEntry) -> URL {
        saveManager.winePrefixesRootURL
            .appendingPathComponent("game-\(game.id.uuidString)", isDirectory: true)
            .standardizedFileURL
    }

    public func inspectContainer(
        for game: GameEntry,
        allGames: [GameEntry],
        activePrefixPaths: Set<String> = [],
        runtimeDefaults: GlobalRuntimeDefaults = GlobalRuntimeDefaults()
    ) -> WineContainerInspection {
        let sharedURL = defaultPrefixURL
        let isolatedURL = isolatedPrefixURL(for: game)
        let sharedSnap = readCandidateSnapshot(at: sharedURL, isShared: true)
        let isolatedSnap = readCandidateSnapshot(at: isolatedURL, isShared: false)

        let rawWineCfg = game.wineConfig ?? WineGameConfig(
            graphicsBackend: runtimeDefaults.wineGraphicsBackend,
            prefixMode: runtimeDefaults.winePrefixMode,
            windowsVersion: runtimeDefaults.wineWindowsVersion,
            enableESync: runtimeDefaults.wineEnableESync,
            enableRetinaMode: runtimeDefaults.wineEnableRetinaMode
        )
        let exeName = Self.resolveEntryBasename(for: game)
        let conflicts: [String] = {
            guard let exeName else { return [] }
            let lower = exeName.lowercased()
            return allGames.compactMap { other in
                guard other.id != game.id, other.preferredBackend == .microWine else { return nil }
                guard let otherExe = Self.resolveEntryBasename(for: other), otherExe.lowercased() == lower else {
                    return nil
                }
                return other.title
            }
        }()

        let hasDualBranch = sharedSnap.saveFileCount > 0 && isolatedSnap.saveFileCount > 0
        let dinputDisabled = GameLaunchConfigResolver.isDirectInputDisabled(game: game, dllOverrides: rawWineCfg.dllOverrides)

        let resolvedURL: URL
        let reason: WinePrefixBindingReason
        if rawWineCfg.prefixMode == .isolated {
            resolvedURL = isolatedURL
            reason = .explicitIsolated
        } else if isolatedSnap.isProvisioned {
            // Pin deterministically once a game has its own provisioned isolated prefix so launch order never flips saves.
            resolvedURL = isolatedURL
            reason = .existingIsolatedPrefixPinned
        } else if rawWineCfg.hasRegistryDivergence(comparedTo: runtimeDefaults) {
            resolvedURL = isolatedURL
            reason = .registryDivergenceIsolation
        } else if activePrefixPaths.contains(sharedURL.path) {
            resolvedURL = isolatedURL
            reason = .concurrentActiveCollision
        } else {
            resolvedURL = sharedURL
            reason = .sharedDefault
        }

        return WineContainerInspection(
            resolvedPrefixURL: resolvedURL,
            bindingReason: reason,
            sharedCandidate: sharedSnap,
            isolatedCandidate: isolatedSnap,
            hasDualPrefixSaveBranch: hasDualBranch,
            sameExeNameConflicts: conflicts,
            isDirectInputDisabled: dinputDisabled,
            resolvedExeBasename: exeName
        )
    }

    private static func resolveEntryBasename(for game: GameEntry) -> String? {
        if let rel = game.entryRelativePath, !rel.isEmpty {
            let name = URL(fileURLWithPath: rel).lastPathComponent
            if name.lowercased().hasSuffix(".exe") {
                return name
            }
        }
        return EngineFingerprinter.pickPrimaryWindowsExecutable(in: game.rootURL)?.lastPathComponent
    }

    private func readCandidateSnapshot(at prefixURL: URL, isShared: Bool) -> WinePrefixCandidateSnapshot {
        let fm = FileManager.default
        let provisioned = isPrefixProvisioned(at: prefixURL)
        let marker = readPrefixMarker(at: prefixURL)
        let usersDir = prefixURL.appendingPathComponent("drive_c/users", isDirectory: true)
        var saveCount = 0
        var saveBytes: Int64 = 0
        var latestDate: Date?

        if fm.fileExists(atPath: usersDir.path),
           let enumerator = fm.enumerator(
                at: usersDir,
                includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey, .contentModificationDateKey],
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
           ) {
            let ignoredExts: Set<String> = ["lnk", "tmp", "log", "reg", "ini", "dat"]
            for case let fileURL as URL in enumerator {
                let relDepth = fileURL.pathComponents.count - usersDir.pathComponents.count
                if relDepth > 6 {
                    enumerator.skipDescendants()
                    continue
                }
                let values = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey, .contentModificationDateKey])
                if values?.isSymbolicLink == true { continue }
                guard values?.isRegularFile == true else { continue }
                let lowerPath = fileURL.path.lowercased()
                if lowerPath.contains("/temp/") || lowerPath.contains("/internet cache/") || lowerPath.contains("/recent/") {
                    continue
                }
                let ext = fileURL.pathExtension.lowercased()
                if ignoredExts.contains(ext) && !lowerPath.contains("save") {
                    continue
                }
                saveCount += 1
                saveBytes += Int64(values?.fileSize ?? 0)
                if let mtime = values?.contentModificationDate {
                    if latestDate == nil || mtime > latestDate! {
                        latestDate = mtime
                    }
                }
            }
        }

        return WinePrefixCandidateSnapshot(
            prefixURL: prefixURL,
            isShared: isShared,
            isProvisioned: provisioned,
            saveFileCount: saveCount,
            totalSaveBytes: saveBytes,
            latestSaveModifiedAt: latestDate,
            appliedWindowsVersion: marker?.windowsVersion,
            appliedRetinaMode: marker?.retinaMode,
            appliedMouseWarp: marker?.mouseWarpOverride
        )
    }

    private func readPrefixMarker(at prefixURL: URL) -> PrefixMarker? {
        let markerURL = prefixURL.appendingPathComponent(Self.prefixMarkerFilename)
        guard let data = try? Data(contentsOf: markerURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(PrefixMarker.self, from: data)
    }

    @discardableResult
    public func cloneDefaultPrefixIfPossible(to targetURL: URL, activePrefixPaths: Set<String> = []) -> Bool {
        let fm = FileManager.default
        let dst = targetURL.standardizedFileURL
        let src = defaultPrefixURL.standardizedFileURL
        guard dst != src,
              !activePrefixPaths.contains(src.path),
              !isPrefixProvisioned(at: dst),
              isPrefixProvisioned(at: src) else {
            return false
        }
        // Never delete a non-empty unknown destination directory before cloning.
        if fm.fileExists(atPath: dst.path) {
            let existing = (try? fm.contentsOfDirectory(atPath: dst.path)) ?? []
            if !existing.isEmpty {
                return false
            }
            try? fm.removeItem(at: dst)
        }
        do {
            try fm.createDirectory(at: dst.deletingLastPathComponent(), withIntermediateDirectories: true)
            try fm.copyItem(at: src, to: dst)
            return true
        } catch {
            return false
        }
    }

    public func isPrefixProvisioned(at prefixURL: URL) -> Bool {
        let fm = FileManager.default
        let driveC = prefixURL.appendingPathComponent("drive_c", isDirectory: true)
        let marker = prefixURL.appendingPathComponent(Self.prefixMarkerFilename)
        return fm.fileExists(atPath: driveC.path) && fm.fileExists(atPath: marker.path)
    }

    public func needsPrefixUpgrade(at prefixURL: URL) -> Bool {
        let fm = FileManager.default
        let driveC = prefixURL.appendingPathComponent("drive_c", isDirectory: true)
        guard fm.fileExists(atPath: driveC.path) else { return false }

        let markerURL = prefixURL.appendingPathComponent(Self.prefixMarkerFilename)
        guard let data = try? Data(contentsOf: markerURL) else {
            return true
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let marker = try? decoder.decode(PrefixMarker.self, from: data),
              marker.schemaVersion >= Self.currentPrefixSchemaVersion else {
            return true
        }

        let sysArialUni = "/System/Library/Fonts/Supplemental/Arial Unicode.ttf"
        if fm.fileExists(atPath: sysArialUni) {
            let prefixArialUni = prefixURL.appendingPathComponent("drive_c/windows/Fonts/arialuni.ttf")
            if !fm.fileExists(atPath: prefixArialUni.path) {
                return true
            }
        }
        return false
    }

    public func isDXMTInstalled() -> Bool {
        let dll = dxmtRootURL.appendingPathComponent("x86_64-windows/d3d11.dll")
        return FileManager.default.fileExists(atPath: dll.path)
    }

    public func checkWineDylibHealth(executableURL: URL?) -> Bool {
        guard let executableURL else { return false }
        let fm = FileManager.default
        let exe = executableURL.standardizedFileURL
        guard fm.isExecutableFile(atPath: exe.path) else { return false }

        // Detect incomplete Sikarugir/Wineskin engine plugins (`wswine.bundle`) lacking wrapper Frameworks/libinotify.0.dylib
        if exe.path.contains("wswine.bundle") {
            let binDir = exe.deletingLastPathComponent()
            let bundleDir = binDir.deletingLastPathComponent()
            let libInotify = bundleDir.appendingPathComponent("lib/libinotify.0.dylib")
            let parentInotify = bundleDir.deletingLastPathComponent().appendingPathComponent("libinotify.0.dylib")
            if !fm.fileExists(atPath: libInotify.path) && !fm.fileExists(atPath: parentInotify.path) {
                return false
            }
        }
        return true
    }

    public func hasWine32on64(executableURL: URL?) -> Bool {
        guard let executableURL, checkWineDylibHealth(executableURL: executableURL) else { return false }
        let fm = FileManager.default
        let exe = executableURL.standardizedFileURL
        let binDir = exe.deletingLastPathComponent()
        let wineLibDir = binDir.deletingLastPathComponent().appendingPathComponent("lib/wine", isDirectory: true)
        return fm.isExecutableFile(atPath: binDir.appendingPathComponent("wine32on64").path)
            || fm.isExecutableFile(atPath: binDir.appendingPathComponent("wine32on64-preloader").path)
            || fm.fileExists(atPath: wineLibDir.appendingPathComponent("i386-unix").path)
            || exe.path.contains("Wine-Crossover")
            || exe.path.contains("CrossOver.app")
    }

    public func detectWineFlavor(executableURL: URL?) -> String {
        guard executableURL != nil else { return "Not Installed" }
        if !checkWineDylibHealth(executableURL: executableURL) {
            return "Broken (Missing dylibs)"
        }
        return hasWine32on64(executableURL: executableURL) ? "CrossOver wine32on64" : "Wine WoW64"
    }

    public enum DXMTMetalFXSource: String, Sendable, Equatable {
        case none
        case playfolioSetting
        case dxmtConfigOverride
        case gameConfFile
    }

    public struct DXMTConfigInspection: Sendable, Equatable {
        public let isSwapchainUpscalingActive: Bool
        public let effectiveFactor: Double?
        public let source: DXMTMetalFXSource
        public let hasGameLocalConf: Bool

        public init(
            isSwapchainUpscalingActive: Bool = false,
            effectiveFactor: Double? = nil,
            source: DXMTMetalFXSource = .none,
            hasGameLocalConf: Bool = false
        ) {
            self.isSwapchainUpscalingActive = isSwapchainUpscalingActive
            self.effectiveFactor = effectiveFactor
            self.source = source
            self.hasGameLocalConf = hasGameLocalConf
        }
    }

    private static func parseDXMTUpscaleFactor(fromConfigString text: String, separator: Character) -> Double? {
        for rawEntry in text.split(separator: separator) {
            let trimmed = rawEntry.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || trimmed.hasPrefix("#") || trimmed.hasPrefix("[") { continue }
            let parts = trimmed.split(separator: "=", maxSplits: 1)
            guard parts.count == 2 else { continue }
            let key = parts[0].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if key == "d3d11.metalspatialupscalefactor" {
                let value = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
                return Double(value)
            }
        }
        return nil
    }

    public func inspectDXMTConfig(
        config: WineGameConfig,
        gameRootURL: URL,
        useDXMT: Bool
    ) -> DXMTConfigInspection {
        let localConfURL = gameRootURL.appendingPathComponent("dxmt.conf")
        let hasLocalConf = FileManager.default.fileExists(atPath: localConfURL.path)
        guard useDXMT else {
            return DXMTConfigInspection(hasGameLocalConf: hasLocalConf)
        }

        // Priority: explicit DXMT_CONFIG override > Playfolio per-game selector > local game dxmt.conf
        if let overrideFactor = Self.parseDXMTUpscaleFactor(fromConfigString: config.dxmtConfigOverride, separator: ";") {
            let active = overrideFactor > 1.0
            return DXMTConfigInspection(
                isSwapchainUpscalingActive: active,
                effectiveFactor: active ? overrideFactor : nil,
                source: .dxmtConfigOverride,
                hasGameLocalConf: hasLocalConf
            )
        }

        if let selectedFactor = config.dxmtMetalFXSwapchain.factor, selectedFactor > 1.0 {
            return DXMTConfigInspection(
                isSwapchainUpscalingActive: true,
                effectiveFactor: selectedFactor,
                source: .playfolioSetting,
                hasGameLocalConf: hasLocalConf
            )
        }

        if hasLocalConf, let confText = try? String(contentsOf: localConfURL, encoding: .utf8),
           let fileFactor = Self.parseDXMTUpscaleFactor(fromConfigString: confText, separator: "\n"),
           fileFactor > 1.0 {
            return DXMTConfigInspection(
                isSwapchainUpscalingActive: true,
                effectiveFactor: fileFactor,
                source: .gameConfFile,
                hasGameLocalConf: true
            )
        }

        return DXMTConfigInspection(hasGameLocalConf: hasLocalConf)
    }

    public func shouldUseDXMT(config: WineGameConfig, game: GameEntry? = nil) -> Bool {
        guard isDXMTInstalled() else { return false }
        switch config.graphicsBackend {
        case .dxmt:
            return true
        case .wined3d:
            return false
        case .auto:
            guard hardware.isAppleSilicon else { return false }
            if let game {
                let classic2DEngines: Set<GameEngine> = [.kirikiri, .rpgMakerRGSS, .rpgMaker2k, .onscripter]
                if classic2DEngines.contains(game.engine) {
                    return false
                }
                if game.engine == .windowsNative {
                    let detail = (game.subEngineDetail ?? "").lowercased()
                    let twoDMarkers = ["wolf", "artemis", "siglus", "bgi", "ethornell", "yu-ris", "catsystem"]
                    if twoDMarkers.contains(where: { detail.contains($0) }) {
                        return false
                    }
                }
            }
            return true
        }
    }

    public func inspectStatus(wineExecutableURL: URL? = nil) -> MicroWineStatus {
        let fm = FileManager.default
        let storage = RuntimeStorageManager(runtimesRootURL: saveManager.runtimesRootURL)

        var prefixCount = 0
        var totalPrefixBytes: Int64 = 0
        let prefixesRoot = saveManager.winePrefixesRootURL
        if fm.fileExists(atPath: prefixesRoot.path),
           let items = try? fm.contentsOfDirectory(at: prefixesRoot, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) {
            for item in items {
                var isDir: ObjCBool = false
                if fm.fileExists(atPath: item.path, isDirectory: &isDir), isDir.boolValue {
                    prefixCount += 1
                    totalPrefixBytes += storage.directorySizeBytes(at: item)
                }
            }
        }

        let dxmtReady = isDXMTInstalled()
        let dxmtBytes = dxmtReady ? storage.directorySizeBytes(at: dxmtRootURL) : 0
        let dxmtVersion: String? = {
            guard dxmtReady else { return nil }
            let manifestURL = dxmtRootURL.appendingPathComponent(Self.dxmtManifestFilename)
            guard let data = try? Data(contentsOf: manifestURL) else { return "Installed" }
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return (try? decoder.decode(DXMTManifest.self, from: data))?.version ?? "Installed"
        }()

        let wineBroken = wineExecutableURL != nil ? !checkWineDylibHealth(executableURL: wineExecutableURL) : false
        let wine32on64 = wineExecutableURL != nil ? hasWine32on64(executableURL: wineExecutableURL) : false

        let ready = isPrefixProvisioned(at: defaultPrefixURL)
        return MicroWineStatus(
            defaultPrefixReady: ready,
            defaultPrefixNeedsUpgrade: ready && needsPrefixUpgrade(at: defaultPrefixURL),
            prefixCount: prefixCount,
            totalPrefixBytes: totalPrefixBytes,
            dxmtInstalled: dxmtReady,
            dxmtVersion: dxmtVersion,
            dxmtBytes: dxmtBytes,
            wineRuntimeBroken: wineBroken,
            hasWine32on64: wine32on64
        )
    }

    // MARK: - Wine Companion Tools

    public func companionBinary(_ name: String, near wineExecutable: URL) -> URL? {
        let binDir = wineExecutable.standardizedFileURL.deletingLastPathComponent()
        let candidate = binDir.appendingPathComponent(name)
        return FileManager.default.isExecutableFile(atPath: candidate.path) ? candidate : nil
    }

    public func wineLibraryDirectory(near wineExecutable: URL) -> URL? {
        let binDir = wineExecutable.standardizedFileURL.deletingLastPathComponent()
        let libDir = binDir.deletingLastPathComponent().appendingPathComponent("lib", isDirectory: true)
        return FileManager.default.fileExists(atPath: libDir.path) ? libDir : nil
    }

    // MARK: - Environment & Arguments Builder

    public static func resolveAutoLocale(for game: GameEntry, targetExeURL: URL) -> String {
        if let explicit = game.localePreset.lcAllValue {
            return explicit
        }
        switch game.encodingPreference {
        case .gbk:
            return LocalePreset.zhCN.lcAllValue ?? "zh_CN.UTF-8"
        case .shiftJIS:
            return LocalePreset.jaJP.lcAllValue ?? "ja_JP.UTF-8"
        case .utf8, .auto:
            break
        }

        let probe = "\(game.title) \(targetExeURL.lastPathComponent) \(game.rootURL.lastPathComponent)"
        let scalars = probe.unicodeScalars
        let hasKana = scalars.contains { (0x3040...0x30FF).contains($0.value) }
        if hasKana {
            return LocalePreset.jaJP.lcAllValue ?? "ja_JP.UTF-8"
        }
        let hasHan = scalars.contains { (0x4E00...0x9FFF).contains($0.value) }
        if hasHan {
            return LocalePreset.zhCN.lcAllValue ?? "zh_CN.UTF-8"
        }
        return LocalePreset.jaJP.lcAllValue ?? "ja_JP.UTF-8"
    }

    public func buildLaunchEnvironmentAndArgs(
        for game: GameEntry,
        wineExecutable: URL,
        targetExeURL: URL,
        prefixURL: URL,
        saveDirectoryURL: URL,
        configOverride: WineGameConfig? = nil
    ) -> (environment: [String: String], arguments: [String], notes: [String]) {
        let config = configOverride ?? game.wineConfig ?? WineGameConfig()
        var env = ProcessInfo.processInfo.environment

        env["WINEPREFIX"] = prefixURL.path
        env["WINEARCH"] = "win64"
        env["WINEDEBUG"] = "-all,err+all"
        env["WINEESYNC"] = config.enableESync ? "1" : "0"

        // Auto-select zh_CN vs ja_JP locale based on explicit preset, encoding, or script/title glyphs
        let localeValue = Self.resolveAutoLocale(for: game, targetExeURL: targetExeURL)
        env["LANG"] = localeValue
        env["LC_ALL"] = localeValue

        let binDir = wineExecutable.standardizedFileURL.deletingLastPathComponent().path
        let existingPath = env["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"
        if !existingPath.split(separator: ":").contains(Substring(binDir)) {
            env["PATH"] = "\(binDir):\(existingPath)"
        }

        if let libDir = wineLibraryDirectory(near: wineExecutable) {
            let existingDyld = env["DYLD_FALLBACK_LIBRARY_PATH"] ?? "/usr/lib"
            env["DYLD_FALLBACK_LIBRARY_PATH"] = "\(libDir.path):\(existingDyld)"
        }

        let useDXMT = shouldUseDXMT(config: config, game: game)
        var overrides = ["winemenubuilder.exe=d"]
        if useDXMT {
            overrides.append("d3d11,d3d10core,dxgi=n,b")
            env["MVK_CONFIG_RESUME_LOST_DEVICE"] = "1"
            let dxmtPaths = [
                dxmtRootURL.appendingPathComponent("x86_64-unix").path,
                dxmtRootURL.appendingPathComponent("x86_64-windows").path,
                dxmtRootURL.appendingPathComponent("i386-windows").path
            ].filter { FileManager.default.fileExists(atPath: $0) }
            if !dxmtPaths.isEmpty {
                let existingDLLPath = env["WINEDLLPATH"]
                let joined = dxmtPaths.joined(separator: ":")
                env["WINEDLLPATH"] = existingDLLPath.map { "\(joined):\($0)" } ?? joined
            }
        }

        let extraOverrides = config.dllOverrides.trimmingCharacters(in: .whitespacesAndNewlines)
        let parsedOverrides = GameLaunchConfigResolver.parseDLLOverrides(extraOverrides)
        let hasExplicitDInput = parsedOverrides.contains { $0.module == "dinput" || $0.module == "dinput8" }
        if game.engine == .kirikiri && !hasExplicitDInput {
            // Avoid CrossOver 23.7 dinput/mouse.c WH_MOUSE_LL critical-section deadlock/sluggish cursor in KiriKiri2;
            // KiriKiri2 uses native Win32 WM_MOUSEMOVE/WM_LBUTTONDOWN cleanly without dinput hooks.
            overrides.append("dinput=d;dinput8=d")
        }
        if !extraOverrides.isEmpty {
            overrides.append(extraOverrides)
        }
        env["WINEDLLOVERRIDES"] = overrides.joined(separator: ";")
        let dxmtInspection = inspectDXMTConfig(config: config, gameRootURL: game.rootURL, useDXMT: useDXMT)
        let trimmedDXMTConfig = config.dxmtConfigOverride.trimmingCharacters(in: .whitespacesAndNewlines)
        var effectiveDXMTConfigParts: [String] = []
        if useDXMT && !trimmedDXMTConfig.isEmpty {
            effectiveDXMTConfigParts.append(trimmedDXMTConfig)
        }
        if useDXMT && dxmtInspection.isSwapchainUpscalingActive, let factor = dxmtInspection.effectiveFactor {
            if env["DXMT_METALFX_SPATIAL_SWAPCHAIN"] != "0" {
                env["DXMT_METALFX_SPATIAL_SWAPCHAIN"] = "1"
            }
            if dxmtInspection.source == .playfolioSetting {
                let factorStr = factor.truncatingRemainder(dividingBy: 1) == 0 ? String(format: "%.0f", factor) : String(format: "%.1f", factor)
                effectiveDXMTConfigParts.append("d3d11.metalSpatialUpscaleFactor=\(factorStr)")
            }
        }
        if useDXMT && !effectiveDXMTConfigParts.isEmpty {
            env["DXMT_CONFIG"] = effectiveDXMTConfigParts.joined(separator: ";")
        }
        env["HAKU_SAVE_DIR"] = saveDirectoryURL.path
        if config.enableMetalHUD {
            env["MTL_HUD_ENABLED"] = "1"
        }

        var args: [String] = []
        if let desktop = config.virtualDesktop?.trimmingCharacters(in: .whitespacesAndNewlines),
           !desktop.isEmpty {
            args.append(contentsOf: ["explorer", "/desktop=Playfolio,\(desktop)", targetExeURL.path])
        } else {
            args.append(targetExeURL.path)
        }
        args.append(contentsOf: game.customArguments)

        var notes = [
            "Micro-Wine prefix: \(prefixURL.lastPathComponent)",
            "Locale: \(localeValue) · ESync: \(config.enableESync ? "ON" : "OFF")"
        ]
        if useDXMT {
            if dxmtInspection.isSwapchainUpscalingActive, let factor = dxmtInspection.effectiveFactor {
                let factorStr = factor.truncatingRemainder(dividingBy: 1) == 0 ? String(format: "%.0f", factor) : String(format: "%.1f", factor)
                notes.append("Graphics: DXMT MetalFX Swapchain (\(factorStr)×) · outer window upscaling paused")
            } else {
                notes.append("Graphics: DXMT (D3D10/11 → Metal)")
            }
        } else {
            notes.append("Graphics: WineD3D (OpenGL / DirectDraw)")
        }
        if config.enableMetalHUD {
            notes.append("Metal HUD: ON")
        }
        return (env, args, notes)
    }

    // MARK: - Prefix Provisioning & CJK Registry Setup

    private static let macSystemCJKFontLinks: [(systemPath: String, linkName: String)] = [
        ("/System/Library/Fonts/Supplemental/Arial Unicode.ttf", "arialuni.ttf"),
        ("/System/Library/Fonts/STHeiti Medium.ttc", "stheiti.ttc"),
        ("/System/Library/Fonts/Hiragino Sans GB.ttc", "hiraginosansgb.ttc"),
        ("/System/Library/Fonts/Supplemental/Songti.ttc", "songti.ttc"),
        ("/System/Library/Fonts/ヒラギノ角ゴシック W3.ttc", "hiraginosans.ttc"),
        ("/System/Library/Fonts/ヒラギノ明朝 ProN.ttc", "hiraginomincho.ttc")
    ]

    @discardableResult
    public static func installSystemCJKFontLinks(into prefixURL: URL, fm: FileManager = .default) -> Int {
        let fontsDir = prefixURL.appendingPathComponent("drive_c/windows/Fonts", isDirectory: true)
        try? fm.createDirectory(at: fontsDir, withIntermediateDirectories: true)
        var linkedCount = 0
        for item in macSystemCJKFontLinks {
            guard fm.fileExists(atPath: item.systemPath) else { continue }
            let dstURL = fontsDir.appendingPathComponent(item.linkName)
            if (try? fm.attributesOfItem(atPath: dstURL.path)) != nil {
                try? fm.removeItem(at: dstURL)
            }
            do {
                try fm.createSymbolicLink(at: dstURL, withDestinationURL: URL(fileURLWithPath: item.systemPath))
                linkedCount += 1
            } catch {
                // Skip non-critical symlink errors
            }
        }
        return linkedCount
    }

    public static func encodeRegMultiSZ(_ values: [String]) -> String {
        var bytes: [UInt8] = []
        for value in values {
            for unit in value.utf16 {
                bytes.append(UInt8(unit & 0xFF))
                bytes.append(UInt8((unit >> 8) & 0xFF))
            }
            bytes.append(0x00)
            bytes.append(0x00)
        }
        bytes.append(0x00)
        bytes.append(0x00)
        let hexList = bytes.map { String(format: "%02x", $0) }.joined(separator: ",")
        return "hex(7):\(hexList)"
    }

    public static func encodeRegFileUTF16LE(_ content: String) -> Data {
        let crlf = content
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\n", with: "\r\n")
        var data = Data([0xFF, 0xFE])
        if let encoded = crlf.data(using: .utf16LittleEndian) {
            data.append(encoded)
        }
        return data
    }

    public static func buildPrefixRegistryFile(config: WineGameConfig) -> String {
        let retinaValue = config.enableRetinaMode ? "y" : "n"
        let mouseWarpValue = config.mouseWarpOverride.registryValue ?? "disable"
        let cjkSystemLink = encodeRegMultiSZ([
            "arialuni.ttf,Arial Unicode MS",
            "stheiti.ttc,Heiti SC",
            "hiraginosans.ttc,Hiragino Sans",
            "hiraginosansgb.ttc,Hiragino Sans GB"
        ])
        let systemLinkTargets = [
            "Tahoma",
            "Segoe UI",
            "Microsoft Sans Serif",
            "MS Sans Serif",
            "Lucida Sans Unicode",
            "Arial",
            "System",
            "Fixedsys",
            "SimSun",
            "NSimSun",
            "Microsoft YaHei",
            "Microsoft YaHei UI",
            "MS Gothic",
            "MS PGothic",
            "MS UI Gothic",
            "Meiryo",
            "Meiryo UI",
            "Yu Gothic",
            "Yu Gothic UI"
        ]
        let systemLinkLines = systemLinkTargets
            .map { "\"\($0)\"=\(cjkSystemLink)" }
            .joined(separator: "\n")

        return """
        Windows Registry Editor Version 5.00

        [HKEY_CURRENT_USER\\Software\\Wine]
        "Version"="\(config.windowsVersion.rawValue)"

        [HKEY_CURRENT_USER\\Software\\Wine\\Mac Driver]
        "RetinaMode"="\(retinaValue)"
        "LeftCommandIsCtrl"="N"
        "LeftOptionIsAlt"="Y"

        [HKEY_CURRENT_USER\\Software\\Wine\\DirectInput]
        "MouseWarpOverride"="\(mouseWarpValue)"

        [HKEY_LOCAL_MACHINE\\Software\\Microsoft\\Windows NT\\CurrentVersion\\Fonts]
        "Arial Unicode MS (TrueType)"="arialuni.ttf"
        "Heiti SC (TrueType)"="stheiti.ttc"
        "Hiragino Sans GB (TrueType)"="hiraginosansgb.ttc"
        "Songti SC (TrueType)"="songti.ttc"
        "Hiragino Sans (TrueType)"="hiraginosans.ttc"
        "Hiragino Mincho ProN (TrueType)"="hiraginomincho.ttc"

        [HKEY_LOCAL_MACHINE\\Software\\Microsoft\\Windows NT\\CurrentVersion\\FontLink\\SystemLink]
        \(systemLinkLines)

        [HKEY_LOCAL_MACHINE\\Software\\Microsoft\\Windows NT\\CurrentVersion\\FontSubstitutes]
        "MS Shell Dlg"="Arial Unicode MS"
        "MS Shell Dlg 2"="Arial Unicode MS"
        "MS Sans Serif"="Arial Unicode MS"
        "SimSun"="Arial Unicode MS"
        "NSimSun"="Arial Unicode MS"
        "Microsoft YaHei"="Arial Unicode MS"
        "Microsoft YaHei UI"="Arial Unicode MS"
        "MingLiU"="Arial Unicode MS"
        "PMingLiU"="Arial Unicode MS"
        "宋体"="Arial Unicode MS"
        "新宋体"="Arial Unicode MS"
        "微软雅黑"="Arial Unicode MS"
        "SimHei"="Heiti SC"
        "黑体"="Heiti SC"
        "MS Gothic"="Hiragino Sans"
        "MS PGothic"="Hiragino Sans"
        "MS UI Gothic"="Hiragino Sans"
        "Meiryo"="Hiragino Sans"
        "Meiryo UI"="Hiragino Sans"
        "Yu Gothic"="Hiragino Sans"
        "Yu Gothic UI"="Hiragino Sans"
        "ＭＳ ゴシック"="Hiragino Sans"
        "ＭＳ Ｐゴシック"="Hiragino Sans"
        "MS Mincho"="Hiragino Mincho ProN"
        "MS PMincho"="Hiragino Mincho ProN"
        "ＭＳ 明朝"="Hiragino Mincho ProN"

        [-HKEY_CURRENT_USER\\Software\\Wine\\Fonts\\Replacements]

        [HKEY_CURRENT_USER\\Software\\Wine\\Fonts\\Replacements]
        "MS Shell Dlg"="Arial Unicode MS"
        "MS Shell Dlg 2"="Arial Unicode MS"
        "MS Sans Serif"="Arial Unicode MS"
        "SimSun"="Arial Unicode MS"
        "NSimSun"="Arial Unicode MS"
        "Microsoft YaHei"="Arial Unicode MS"
        "Microsoft YaHei UI"="Arial Unicode MS"
        "MingLiU"="Arial Unicode MS"
        "PMingLiU"="Arial Unicode MS"
        "宋体"="Arial Unicode MS"
        "新宋体"="Arial Unicode MS"
        "微软雅黑"="Arial Unicode MS"
        "SimHei"="Heiti SC"
        "黑体"="Heiti SC"
        "MS Gothic"="Hiragino Sans"
        "MS PGothic"="Hiragino Sans"
        "MS UI Gothic"="Hiragino Sans"
        "Meiryo"="Hiragino Sans"
        "Meiryo UI"="Hiragino Sans"
        "Yu Gothic"="Hiragino Sans"
        "Yu Gothic UI"="Hiragino Sans"
        "ＭＳ ゴシック"="Hiragino Sans"
        "ＭＳ Ｐゴシック"="Hiragino Sans"
        "MS Mincho"="Hiragino Mincho ProN"
        "MS PMincho"="Hiragino Mincho ProN"
        "ＭＳ 明朝"="Hiragino Mincho ProN"

        """
    }

    public static func buildManagedRegistryDeltaFile(config: WineGameConfig) -> String {
        let retinaValue = config.enableRetinaMode ? "y" : "n"
        let mouseWarpValue = config.mouseWarpOverride.registryValue ?? "disable"
        return """
        Windows Registry Editor Version 5.00

        [HKEY_CURRENT_USER\\Software\\Wine]
        "Version"="\(config.windowsVersion.rawValue)"

        [HKEY_CURRENT_USER\\Software\\Wine\\Mac Driver]
        "RetinaMode"="\(retinaValue)"

        [HKEY_CURRENT_USER\\Software\\Wine\\DirectInput]
        "MouseWarpOverride"="\(mouseWarpValue)"

        """
    }

    public func needsManagedRegistrySync(at prefixURL: URL, config: WineGameConfig) -> Bool {
        guard isPrefixProvisioned(at: prefixURL), let marker = readPrefixMarker(at: prefixURL) else {
            return false
        }
        let targetWarp = config.mouseWarpOverride.registryValue ?? "disable"
        if marker.windowsVersion != config.windowsVersion.rawValue { return true }
        if let appliedRetina = marker.retinaMode, appliedRetina != config.enableRetinaMode { return true }
        if marker.retinaMode == nil && config.enableRetinaMode { return true }
        if let appliedWarp = marker.mouseWarpOverride, appliedWarp != targetWarp { return true }
        if marker.mouseWarpOverride == nil && targetWarp != "disable" { return true }
        return false
    }

    public func provisionPrefixIfNeeded(
        prefixURL: URL,
        wineExecutable: URL,
        config: WineGameConfig,
        useDXMT: Bool,
        forceReapply: Bool = false
    ) async throws {
        if hardware.isAppleSilicon && !hardware.isRosettaInstalled {
            throw MicroWineError.rosettaRequired
        }

        let wineBin = wineExecutable.standardizedFileURL
        let wineboot = companionBinary("wineboot", near: wineBin)
        let wineserver = companionBinary("wineserver", near: wineBin)
        let libDir = wineLibraryDirectory(near: wineBin)
        let dxmtRoot = dxmtRootURL
        let regContent = Self.buildPrefixRegistryFile(config: config)
        let deltaRegContent = Self.buildManagedRegistryDeltaFile(config: config)
        let alreadyBooted = isPrefixProvisioned(at: prefixURL)
        let needsUpgrade = needsPrefixUpgrade(at: prefixURL)
        let shouldApplyFontsAndRegistry = !alreadyBooted || needsUpgrade || forceReapply
        let shouldSyncManagedDelta = alreadyBooted && !shouldApplyFontsAndRegistry && needsManagedRegistrySync(at: prefixURL, config: config)

        try await Task.detached(priority: .userInitiated) {
            let fm = FileManager.default
            try fm.createDirectory(at: prefixURL, withIntermediateDirectories: true)

            var env = ProcessInfo.processInfo.environment
            env["WINEPREFIX"] = prefixURL.path
            env["WINEARCH"] = "win64"
            env["WINEDEBUG"] = "-all"
            env["WINEDLLOVERRIDES"] = "mscoree,mshtml,winemenubuilder.exe=d"
            env["LANG"] = "ja_JP.UTF-8"
            env["LC_ALL"] = "ja_JP.UTF-8"
            let binPath = wineBin.deletingLastPathComponent().path
            env["PATH"] = "\(binPath):\(env["PATH"] ?? "/usr/bin:/bin")"
            if let libDir {
                env["DYLD_FALLBACK_LIBRARY_PATH"] = "\(libDir.path):/usr/lib"
            }

            if !alreadyBooted {
                if let wineboot {
                    try Self.runSync(executable: wineboot, args: ["--init"], cwd: prefixURL, env: env)
                } else {
                    try Self.runSync(executable: wineBin, args: ["wineboot", "--init"], cwd: prefixURL, env: env)
                }
            }

            if shouldApplyFontsAndRegistry {
                Self.installSystemCJKFontLinks(into: prefixURL, fm: fm)

                let regURL = prefixURL.appendingPathComponent("haku_cjk_fonts.reg")
                let regData = Self.encodeRegFileUTF16LE(regContent)
                try regData.write(to: regURL, options: .atomic)
                try Self.runSync(executable: wineBin, args: ["regedit", "/S", regURL.path], cwd: prefixURL, env: env)

                if let wineserver {
                    _ = try? Self.runSync(executable: wineserver, args: ["-w"], cwd: prefixURL, env: env)
                }
            } else if shouldSyncManagedDelta {
                let deltaURL = prefixURL.appendingPathComponent("haku_managed_delta.reg")
                let regData = Self.encodeRegFileUTF16LE(deltaRegContent)
                try regData.write(to: deltaURL, options: .atomic)
                try Self.runSync(executable: wineBin, args: ["regedit", "/S", deltaURL.path], cwd: prefixURL, env: env)

                if let wineserver {
                    _ = try? Self.runSync(executable: wineserver, args: ["-w"], cwd: prefixURL, env: env)
                }
            }

            if useDXMT {
                Self.deployDXMTDLLs(from: dxmtRoot, intoPrefix: prefixURL, fm: fm)
            }

            if shouldApplyFontsAndRegistry || shouldSyncManagedDelta {
                let marker = PrefixMarker(
                    schemaVersion: Self.currentPrefixSchemaVersion,
                    createdAt: Date(),
                    windowsVersion: config.windowsVersion.rawValue,
                    retinaMode: config.enableRetinaMode,
                    mouseWarpOverride: config.mouseWarpOverride.registryValue ?? "disable"
                )
                let encoder = JSONEncoder()
                encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
                encoder.dateEncodingStrategy = .iso8601
                let markerData = try encoder.encode(marker)
                try markerData.write(to: prefixURL.appendingPathComponent(Self.prefixMarkerFilename), options: .atomic)
            }
        }.value
    }

    public func killWineserver(prefixURL: URL, wineExecutable: URL) {
        guard let wineserver = companionBinary("wineserver", near: wineExecutable) else { return }
        var env = ProcessInfo.processInfo.environment
        env["WINEPREFIX"] = prefixURL.path
        _ = try? Self.runSync(executable: wineserver, args: ["-k"], cwd: prefixURL, env: env)
    }

    public func resetPrefix(at prefixURL: URL, wineExecutable: URL?) throws {
        let target = prefixURL.standardizedFileURL
        let root = saveManager.winePrefixesRootURL.standardizedFileURL
        guard target.path.hasPrefix(root.path + "/"), target.path != root.path else {
            throw MicroWineError.prefixResetBlocked(target.path)
        }
        if let wineExecutable {
            killWineserver(prefixURL: target, wineExecutable: wineExecutable)
        }
        let fm = FileManager.default
        if fm.fileExists(atPath: target.path) {
            try fm.removeItem(at: target)
        }
    }

    public func launchWinecfg(prefixURL: URL, wineExecutable: URL) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: prefixURL, withIntermediateDirectories: true)

        var env = ProcessInfo.processInfo.environment
        env["WINEPREFIX"] = prefixURL.path
        env["WINEARCH"] = "win64"
        env["WINEDEBUG"] = "-all"
        env["LANG"] = "ja_JP.UTF-8"
        env["LC_ALL"] = "ja_JP.UTF-8"
        let binPath = wineExecutable.deletingLastPathComponent().path
        env["PATH"] = "\(binPath):\(env["PATH"] ?? "/usr/bin:/bin")"
        if let libDir = wineLibraryDirectory(near: wineExecutable) {
            env["DYLD_FALLBACK_LIBRARY_PATH"] = "\(libDir.path):/usr/lib"
        }

        let proc = Process()
        proc.executableURL = wineExecutable
        proc.arguments = ["winecfg"]
        proc.currentDirectoryURL = prefixURL
        proc.environment = env
        try proc.run()
    }

    // MARK: - DXMT Companion Installer (Direct3D 10/11 -> Metal)

    public static func resolveLatestDXMTRelease() async throws -> ResolvedReleaseInfo {
        let releasesHTML = try await RuntimeInstallCatalog.fetchText("https://github.com/3Shain/dxmt/releases")
        let expandedURLs = RuntimeInstallCatalog.regexCaptureGroups(
            in: releasesHTML,
            pattern: #"src="(https://github\.com/[^"]+/releases/expanded_assets/[^"]+)""#
        )
        for expandedURL in expandedURLs.prefix(3) {
            let fragHTML = try await RuntimeInstallCatalog.fetchText(expandedURL)
            let relPaths = RuntimeInstallCatalog.regexCaptureGroups(
                in: fragHTML,
                pattern: #"href="(/[^"]+/releases/download/[^"]+\.tar\.gz)""#
            )
            if let firstRel = relPaths.first(where: { $0.lowercased().contains("dxmt") }),
               let url = URL(string: "https://github.com" + firstRel) {
                let tag = URL(string: expandedURL)?.lastPathComponent ?? "latest"
                return ResolvedReleaseInfo(
                    version: tag,
                    asset: ReleaseAsset(name: url.lastPathComponent, downloadURL: url)
                )
            }
        }
        throw MicroWineError.dxmtAssetNotFound
    }

    public func installDXMT(
        onProgress: @escaping @Sendable (Double, String) -> Void
    ) async throws -> String {
        let storage = RuntimeStorageManager(runtimesRootURL: saveManager.runtimesRootURL)
        storage.appendInstallLog("[dxmt] Resolving latest DXMT Metal release...")
        let release = try await Self.resolveLatestDXMTRelease()
        try Task.checkCancellation()

        storage.appendInstallLog("[dxmt] Downloading \(release.asset.name) (\(release.version))...")
        let downloader = FastFileDownloader()
        let tempArchiveURL = try await downloader.download(
            from: release.asset.downloadURL,
            fileName: release.asset.name,
            onProgress: onProgress
        )
        defer { try? FileManager.default.removeItem(at: tempArchiveURL) }
        try Task.checkCancellation()

        let rootURL = saveManager.runtimesRootURL
        let stagingDir = rootURL.appendingPathComponent(".staging-dxmt-\(UUID().uuidString)", isDirectory: true)
        let finalDir = dxmtRootURL

        try await Task.detached(priority: .userInitiated) {
            let fm = FileManager.default
            defer {
                if fm.fileExists(atPath: stagingDir.path) {
                    try? fm.removeItem(at: stagingDir)
                }
            }
            try fm.createDirectory(at: stagingDir, withIntermediateDirectories: true)
            try Self.runSync(
                executable: URL(fileURLWithPath: "/usr/bin/tar"),
                args: ["-xf", tempArchiveURL.path, "-C", stagingDir.path],
                cwd: stagingDir,
                env: ProcessInfo.processInfo.environment
            )

            // Flatten single versioned wrapper folder (e.g., v0.81/) if present
            if !fm.fileExists(atPath: stagingDir.appendingPathComponent("x86_64-windows").path),
               let children = try? fm.contentsOfDirectory(at: stagingDir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]),
               children.count == 1 {
                let wrapper = children[0]
                if fm.fileExists(atPath: wrapper.appendingPathComponent("x86_64-windows").path),
                   let subitems = try? fm.contentsOfDirectory(at: wrapper, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
                    for item in subitems {
                        try fm.moveItem(at: item, to: stagingDir.appendingPathComponent(item.lastPathComponent))
                    }
                    try? fm.removeItem(at: wrapper)
                }
            }

            let d3d11Check = stagingDir.appendingPathComponent("x86_64-windows/d3d11.dll")
            guard fm.fileExists(atPath: d3d11Check.path) else {
                throw MicroWineError.toolFailed("Downloaded DXMT package did not contain x86_64-windows/d3d11.dll.")
            }

            _ = try? Self.runSync(
                executable: URL(fileURLWithPath: "/usr/bin/xattr"),
                args: ["-dr", "com.apple.quarantine", stagingDir.path],
                cwd: stagingDir,
                env: ProcessInfo.processInfo.environment
            )

            let manifest = DXMTManifest(
                version: release.version,
                assetName: release.asset.name,
                downloadURL: release.asset.downloadURL.absoluteString,
                installedAt: Date()
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let manifestData = try encoder.encode(manifest)
            try manifestData.write(to: stagingDir.appendingPathComponent(Self.dxmtManifestFilename), options: .atomic)

            try fm.createDirectory(at: rootURL, withIntermediateDirectories: true)
            if fm.fileExists(atPath: finalDir.path) {
                try fm.removeItem(at: finalDir)
            }
            try fm.moveItem(at: stagingDir, to: finalDir)
        }.value

        storage.appendInstallLog("[dxmt] Installed DXMT \(release.version) -> \(finalDir.path)")
        return release.version
    }

    public func uninstallDXMT(moveToTrash: Bool) throws -> Int64 {
        let target = dxmtRootURL.standardizedFileURL
        let root = saveManager.runtimesRootURL.standardizedFileURL
        guard target.path.hasPrefix(root.path + "/"), target.path != root.path else {
            throw MicroWineError.prefixResetBlocked(target.path)
        }
        let fm = FileManager.default
        guard fm.fileExists(atPath: target.path) else { return 0 }
        let storage = RuntimeStorageManager(runtimesRootURL: root)
        let bytes = storage.directorySizeBytes(at: target)
        if moveToTrash {
            try fm.trashItem(at: target, resultingItemURL: nil)
        } else {
            try fm.removeItem(at: target)
        }
        return bytes
    }

    // MARK: - Private Sync Helpers

    private static func deployDXMTDLLs(from dxmtRoot: URL, intoPrefix prefixURL: URL, fm: FileManager) {
        let pairs: [(String, String)] = [
            ("x86_64-windows", "drive_c/windows/system32"),
            ("i386-windows", "drive_c/windows/syswow64")
        ]
        for (srcSub, dstSub) in pairs {
            let srcDir = dxmtRoot.appendingPathComponent(srcSub, isDirectory: true)
            let dstDir = prefixURL.appendingPathComponent(dstSub, isDirectory: true)
            guard fm.fileExists(atPath: srcDir.path),
                  fm.fileExists(atPath: dstDir.path),
                  let dlls = try? fm.contentsOfDirectory(at: srcDir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else {
                continue
            }
            for dll in dlls where dll.pathExtension.lowercased() == "dll" {
                let target = dstDir.appendingPathComponent(dll.lastPathComponent)
                try? fm.removeItem(at: target)
                try? fm.copyItem(at: dll, to: target)
            }
        }
    }

    @discardableResult
    private static func runSync(
        executable: URL,
        args: [String],
        cwd: URL,
        env: [String: String]
    ) throws -> String {
        let proc = Process()
        proc.executableURL = executable
        proc.arguments = args
        proc.currentDirectoryURL = cwd
        proc.environment = env
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = pipe
        try proc.run()
        proc.waitUntilExit()
        let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        if proc.terminationStatus != 0 {
            throw MicroWineError.toolFailed("\(executable.lastPathComponent) exited \(proc.terminationStatus): \(output.prefix(400))")
        }
        return output
    }
}
