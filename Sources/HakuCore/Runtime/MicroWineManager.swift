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

    public func resolveEffectivePrefixURL(for game: GameEntry, activePrefixPaths: Set<String>) -> URL {
        let base = prefixURL(for: game)
        if activePrefixPaths.contains(base.path) {
            return saveManager.winePrefixesRootURL
                .appendingPathComponent("game-\(game.id.uuidString)", isDirectory: true)
                .standardizedFileURL
        }
        return base
    }

    @discardableResult
    public func cloneDefaultPrefixIfPossible(to targetURL: URL) -> Bool {
        let fm = FileManager.default
        let dst = targetURL.standardizedFileURL
        let src = defaultPrefixURL.standardizedFileURL
        guard dst != src,
              !isPrefixProvisioned(at: dst),
              isPrefixProvisioned(at: src) else {
            return false
        }
        do {
            try fm.createDirectory(at: dst.deletingLastPathComponent(), withIntermediateDirectories: true)
            if fm.fileExists(atPath: dst.path) {
                try fm.removeItem(at: dst)
            }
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
        saveDirectoryURL: URL
    ) -> (environment: [String: String], arguments: [String], notes: [String]) {
        let config = game.wineConfig ?? WineGameConfig()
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
        if game.engine == .kirikiri && !extraOverrides.lowercased().contains("dinput") {
            // Avoid CrossOver 23.7 dinput/mouse.c WH_MOUSE_LL critical-section deadlock/sluggish cursor in KiriKiri2;
            // KiriKiri2 uses native Win32 WM_MOUSEMOVE/WM_LBUTTONDOWN cleanly without dinput hooks.
            overrides.append("dinput=d;dinput8=d")
        }
        if !extraOverrides.isEmpty {
            overrides.append(extraOverrides)
        }
        env["WINEDLLOVERRIDES"] = overrides.joined(separator: ";")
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
            notes.append("Graphics: DXMT (D3D10/11 → Metal)")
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
        "MouseWarpOverride"="disable"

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
        let alreadyBooted = isPrefixProvisioned(at: prefixURL)
        let needsUpgrade = needsPrefixUpgrade(at: prefixURL)
        let shouldApplyFontsAndRegistry = !alreadyBooted || needsUpgrade || forceReapply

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
            }

            if useDXMT {
                Self.deployDXMTDLLs(from: dxmtRoot, intoPrefix: prefixURL, fm: fm)
            }

            if shouldApplyFontsAndRegistry {
                let marker = PrefixMarker(
                    schemaVersion: Self.currentPrefixSchemaVersion,
                    createdAt: Date(),
                    windowsVersion: config.windowsVersion.rawValue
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
