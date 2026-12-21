import Foundation

public struct FingerprintResult: Sendable, Hashable {
    public let engine: GameEngine
    public let subEngineDetail: String?
    public let confidence: Double
    public let resolvedRootURL: URL
    public let entryRelativePath: String?
    public let suggestedTitle: String
    public let iconRelativePath: String?
    public let recommendedBackend: RuntimeBackend
    public let suggestedEncoding: TextEncodingPreference
    public let warnings: [String]

    public init(
        engine: GameEngine,
        subEngineDetail: String? = nil,
        confidence: Double,
        resolvedRootURL: URL,
        entryRelativePath: String? = nil,
        suggestedTitle: String,
        iconRelativePath: String? = nil,
        recommendedBackend: RuntimeBackend,
        suggestedEncoding: TextEncodingPreference = .auto,
        warnings: [String] = []
    ) {
        self.engine = engine
        self.subEngineDetail = subEngineDetail
        self.confidence = confidence
        self.resolvedRootURL = resolvedRootURL
        self.entryRelativePath = entryRelativePath
        self.suggestedTitle = suggestedTitle
        self.iconRelativePath = iconRelativePath
        self.recommendedBackend = recommendedBackend
        self.suggestedEncoding = suggestedEncoding
        self.warnings = warnings
    }
}

public enum FingerprinterError: LocalizedError, Sendable {
    case targetDoesNotExist(String)
    case unsupportedFile(String)

    public var errorDescription: String? {
        switch self {
        case .targetDoesNotExist(let path):
            return "Path does not exist: \(path)"
        case .unsupportedFile(let path):
            return "Could not recognize a supported game engine at: \(path)"
        }
    }
}

public struct EngineFingerprinter: Sendable {
    /// Hard native binary Node addons that cannot run in WKWebView and genuinely require NW.js.
    /// `child_process` is intentionally excluded because plugins like `RS_MessageSystem` only reference
    /// it inside optional helper fallbacks and disabled plugins must never trigger NW.js routing.
    private static let highRiskNodeModules = [
        "ffi-napi",
        "ref-napi",
        "greenworks",
        "steamworks",
        "node-ffi",
        "sqlite3",
        "better-sqlite3"
    ]

    private static let enabledPluginRegex = try? NSRegularExpression(
        pattern: #"\{\s*"name"\s*:\s*"([^"]+)"\s*,\s*"status"\s*:\s*true\b"#
    )
    private static let jsBlockCommentRegex = try? NSRegularExpression(pattern: #"/\*[\s\S]*?\*/"#)
    private static let jsLineCommentRegex = try? NSRegularExpression(pattern: #"//[^\n\r]*"#)

    private static let htmlTitleRegex = try? NSRegularExpression(pattern: #"<title>\s*([^<]+?)\s*</title>"#, options: [.caseInsensitive])
    private static let renpyNameRegex = try? NSRegularExpression(pattern: #"config\.name\s*=\s*(?:_\(\s*)?["']([^"']+)["']"#)

    private static let hardSkipExeSubstrings = [
        "unins", "uninstall", "dxsetup", "vcredist", "crashhandler", "unitycrashhandler", "redist"
    ]
    private static let lowPriorityExeSubstrings = [
        "setup", "config", "update", "updater", "reporter", "launcher_update"
    ]

    public init() {}

    /// Detects a single game or scans immediate child folders if given a collection directory.
    public func scanBatch(at url: URL) throws -> [FingerprintResult] {
        let fm = FileManager.default
        var isDirectory: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDirectory) else {
            throw FingerprinterError.targetDoesNotExist(url.path)
        }

        if let single = try? detect(at: url) {
            return [single]
        }

        guard isDirectory.boolValue else {
            throw FingerprinterError.unsupportedFile(url.path)
        }

        let subdirs = visibleSubdirectories(at: url, fm: fm)
        var results: [FingerprintResult] = []
        for subdir in subdirs {
            if let detected = try? detect(at: subdir) {
                results.append(detected)
            }
        }

        if results.isEmpty {
            throw FingerprinterError.unsupportedFile(url.path)
        }
        return results
    }

    public func detect(at url: URL) throws -> FingerprintResult {
        let fm = FileManager.default
        var isDirectory: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDirectory) else {
            throw FingerprinterError.targetDoesNotExist(url.path)
        }

        if !isDirectory.boolValue {
            let ext = url.pathExtension.lowercased()
            if ext == "swf" {
                let parent = url.deletingLastPathComponent()
                let title = url.deletingPathExtension().lastPathComponent
                return FingerprintResult(
                    engine: .flash,
                    subEngineDetail: "Adobe Flash (.swf)",
                    confidence: 0.99,
                    resolvedRootURL: parent,
                    entryRelativePath: url.lastPathComponent,
                    suggestedTitle: title,
                    recommendedBackend: .ruffle
                )
            }
            if ext == "exe" {
                let parent = url.deletingLastPathComponent()
                if let detected = detectAtExactRoot(parent, fm: fm) {
                    return FingerprintResult(
                        engine: detected.engine,
                        subEngineDetail: detected.subEngineDetail,
                        confidence: detected.confidence,
                        resolvedRootURL: detected.resolvedRootURL,
                        entryRelativePath: detected.engine == .windowsNative ? url.lastPathComponent : detected.entryRelativePath,
                        suggestedTitle: detected.suggestedTitle,
                        iconRelativePath: detected.iconRelativePath,
                        recommendedBackend: detected.recommendedBackend,
                        suggestedEncoding: detected.suggestedEncoding,
                        warnings: detected.warnings
                    )
                }
                return windowsNativeResult(
                    root: parent,
                    detail: "Windows Executable (\(url.lastPathComponent))",
                    entry: url.lastPathComponent,
                    confidence: 0.85
                )
            }
            throw FingerprinterError.unsupportedFile(url.path)
        }

        // Unwrap up to 2 single-subdirectory wrapper levels when no direct engine markers exist.
        var candidateRoot = url
        for _ in 0..<2 {
            if let direct = detectAtExactRoot(candidateRoot, fm: fm) {
                return direct
            }
            let subdirs = visibleSubdirectories(at: candidateRoot, fm: fm)
            if subdirs.count == 1, visibleRegularFiles(at: candidateRoot, fm: fm).isEmpty {
                candidateRoot = subdirs[0]
            } else {
                break
            }
        }

        if let detected = detectAtExactRoot(candidateRoot, fm: fm) {
            return detected
        }

        throw FingerprinterError.unsupportedFile(url.path)
    }

    private func detectAtExactRoot(_ root: URL, fm: FileManager) -> FingerprintResult? {
        let rootEntries = directoryEntries(at: root, fm: fm)
        let lowerMap = Dictionary(uniqueKeysWithValues: rootEntries.map { ($0.lastPathComponent.lowercased(), $0) })

        // 1. RPG Maker MZ: index.html + js/rmmz_core.js (or root data/System.json + js/)
        if let indexURL = lowerMap["index.html"],
           (fileExists(root.appendingPathComponent("js/rmmz_core.js"), fm: fm) ||
            (fileExists(root.appendingPathComponent("data/System.json"), fm: fm) &&
             fileExists(root.appendingPathComponent("js"), fm: fm) &&
             !fileExists(root.appendingPathComponent("tyrano"), fm: fm) &&
             !fileExists(root.appendingPathComponent("js/rpg_core.js"), fm: fm))) {
            let meta = inspectRPGMakerWeb(baseDir: root, isMZ: true, fm: fm)
            let warnings = meta.usesNativeNode ? [
                "Detected native Node.js plugin reference (\(meta.matchedModules.joined(separator: ", "))). Recommended backend: NW.js."
            ] : []
            return FingerprintResult(
                engine: .rpgMakerMZ,
                subEngineDetail: "RPG Maker MZ",
                confidence: 0.98,
                resolvedRootURL: root,
                entryRelativePath: indexURL.lastPathComponent,
                suggestedTitle: meta.title ?? root.lastPathComponent,
                iconRelativePath: meta.iconRelPath,
                recommendedBackend: meta.usesNativeNode ? .nwjs : .wkWebView,
                warnings: warnings
            )
        }

        // 2. RPG Maker MV
        let mvBase: URL? = {
            let www = root.appendingPathComponent("www")
            if fileExists(www.appendingPathComponent("index.html"), fm: fm) &&
                (fileExists(www.appendingPathComponent("js/rpg_core.js"), fm: fm) ||
                 fileExists(www.appendingPathComponent("data/System.json"), fm: fm)) {
                return www
            }
            if lowerMap["index.html"] != nil && fileExists(root.appendingPathComponent("js/rpg_core.js"), fm: fm) {
                return root
            }
            return nil
        }()
        if let mvBase {
            let prefix = mvBase == root ? "" : "www/"
            let meta = inspectRPGMakerWeb(baseDir: mvBase, rootDir: root, prefix: prefix, isMZ: false, fm: fm)
            var warnings: [String] = []
            if meta.usesNativeNode {
                warnings.append("Detected native Node.js plugin reference (\(meta.matchedModules.joined(separator: ", "))). Recommended backend: NW.js.")
            }
            if meta.hasOggOnlyAudio {
                warnings.append("This RPG Maker MV game uses .ogg-only audio without .m4a tracks. macOS WKWebView may play silently; switch backend to NW.js if you need audio.")
            }
            return FingerprintResult(
                engine: .rpgMakerMV,
                subEngineDetail: "RPG Maker MV",
                confidence: 0.97,
                resolvedRootURL: root,
                entryRelativePath: "\(prefix)index.html",
                suggestedTitle: meta.title ?? root.lastPathComponent,
                iconRelativePath: meta.iconRelPath,
                recommendedBackend: meta.usesNativeNode ? .nwjs : .wkWebView,
                warnings: warnings
            )
        }

        // 3. TyranoScript / TyranoBuilder
        if let indexURL = lowerMap["index.html"],
           (lowerMap["tyrano"] != nil || fileExists(root.appendingPathComponent("data/scenario/first.ks"), fm: fm)) {
            let title = readPackageJSONName(at: root, fm: fm)
                ?? readHTMLTitle(at: indexURL)
                ?? root.lastPathComponent
            return FingerprintResult(
                engine: .tyrano,
                subEngineDetail: "TyranoScript / TyranoBuilder",
                confidence: 0.96,
                resolvedRootURL: root,
                entryRelativePath: indexURL.lastPathComponent,
                suggestedTitle: title,
                recommendedBackend: .wkWebView
            )
        }

        // 4. RPG Maker XP / VX / VX Ace (RGSS)
        let rgssMarkers = [
            "game.rgssad": "RPG Maker XP (RGSS1)",
            "game.rgss2a": "RPG Maker VX (RGSS2)",
            "game.rgss3a": "RPG Maker VX Ace (RGSS3)"
        ]
        let rgssDataMarkers = [
            "Data/Scripts.rxdata": "RPG Maker XP (Unpacked)",
            "Data/Scripts.rvdata": "RPG Maker VX (Unpacked)",
            "Data/Scripts.rvdata2": "RPG Maker VX Ace (Unpacked)",
            "Data/Actors.rxdata": "RPG Maker XP",
            "Data/Actors.rvdata": "RPG Maker VX",
            "Data/Actors.rvdata2": "RPG Maker VX Ace"
        ]
        let matchedArchive = rgssMarkers.first { lowerMap[$0.key] != nil }
        let matchedData = rgssDataMarkers.first { fileExists(root.appendingPathComponent($0.key), fm: fm) }
        let hasRGSSDLL = rootEntries.contains {
            let lower = $0.lastPathComponent.lowercased()
            return lower.hasPrefix("rgss") && lower.hasSuffix(".dll")
        }
        if (lowerMap["game.ini"] != nil && (matchedArchive != nil || matchedData != nil || hasRGSSDLL)) ||
           matchedArchive != nil ||
           matchedData != nil {
            let subDetail = matchedArchive?.value ?? matchedData?.value ?? "RGSS"
            let iniTitle = lowerMap["game.ini"].flatMap { readINIValue(at: $0, key: "Title") }
            let extraDLLs = collectNonRGSSDLLNames(at: root, fm: fm)
            var warnings: [String] = []
            let backend: RuntimeBackend
            let entryPath: String?
            if !extraDLLs.isEmpty, let winExe = Self.pickPrimaryWindowsExecutable(in: root, fm: fm) {
                backend = .microWine
                entryPath = winExe.lastPathComponent
            } else {
                backend = .mkxpZ
                entryPath = lowerMap["game.ini"]?.lastPathComponent
                if !extraDLLs.isEmpty {
                    warnings.append("Contains Windows DLL (\(extraDLLs.prefix(3).joined(separator: ", "))). If mkxp-z hits a Win32API error, switch backend to Micro-Wine in Game Settings.")
                }
            }
            return FingerprintResult(
                engine: .rpgMakerRGSS,
                subEngineDetail: subDetail,
                confidence: 0.97,
                resolvedRootURL: root,
                entryRelativePath: entryPath,
                suggestedTitle: iniTitle ?? root.lastPathComponent,
                recommendedBackend: backend,
                warnings: warnings
            )
        }

        // 5. RPG Maker 2000 / 2003
        if lowerMap["rpg_rt.ldb"] != nil || lowerMap["rpg_rt.lmt"] != nil {
            let iniTitle = lowerMap["rpg_rt.ini"].flatMap { readINIValue(at: $0, key: "GameTitle") }
            return FingerprintResult(
                engine: .rpgMaker2k,
                subEngineDetail: "RPG Maker 2000 / 2003",
                confidence: 0.97,
                resolvedRootURL: root,
                entryRelativePath: (lowerMap["rpg_rt.ldb"] ?? lowerMap["rpg_rt.lmt"])?.lastPathComponent,
                suggestedTitle: iniTitle ?? root.lastPathComponent,
                recommendedBackend: .easyRPG
            )
        }

        // 6. KiriKiri2 / KiriKiriZ
        let xp3Files = rootEntries.filter { $0.pathExtension.lowercased() == "xp3" }
        let hasStartupTJS = lowerMap["startup.tjs"] != nil || fileExists(root.appendingPathComponent("data/startup.tjs"), fm: fm)
        if lowerMap["data.xp3"] != nil || !xp3Files.isEmpty || hasStartupTJS {
            let dlls = collectDLLNames(at: root, fm: fm)
            let winExe = Self.pickPrimaryWindowsExecutable(in: root, fm: fm)
            var warnings: [String] = []
            let backend: RuntimeBackend
            let entryPath: String?
            if !dlls.isEmpty, let winExe {
                backend = .microWine
                entryPath = winExe.lastPathComponent
            } else {
                backend = .kirikiriSDL2
                entryPath = lowerMap["data.xp3"]?.lastPathComponent ?? xp3Files.first?.lastPathComponent
                if !dlls.isEmpty {
                    warnings.append("Contains Windows DLL plugins (\(dlls.prefix(4).joined(separator: ", "))). KirikiriSDL2 cannot load x86 Windows DLLs; switch backend to Micro-Wine in Game Settings if needed.")
                }
            }
            return FingerprintResult(
                engine: .kirikiri,
                subEngineDetail: lowerMap["data.xp3"] != nil ? "KiriKiri2 / Z (data.xp3)" : "KiriKiri2 / Z",
                confidence: 0.95,
                resolvedRootURL: root,
                entryRelativePath: entryPath,
                suggestedTitle: root.lastPathComponent,
                recommendedBackend: backend,
                warnings: warnings
            )
        }

        // 7. ONScripter / NScripter (with encoding auto-sniffing)
        if lowerMap["onscript.nt3"] != nil || lowerMap["arc.ns3"] != nil {
            return FingerprintResult(
                engine: .onscripter,
                subEngineDetail: "ONScripter V3 (MiNE nt3/ns3)",
                confidence: 0.96,
                resolvedRootURL: root,
                entryRelativePath: (lowerMap["onscript.nt3"] ?? lowerMap["arc.ns3"])?.lastPathComponent,
                suggestedTitle: root.lastPathComponent,
                recommendedBackend: .onscripterYuri,
                warnings: [
                    "Detected MiNE V3 encrypted package (onscript.nt3 / arc.ns3). Standard open-source ONScripter-Yuri may not decrypt proprietary V3 scripts without a compatible community patch."
                ]
            )
        }
        if lowerMap["onscript.nt2"] != nil {
            return FingerprintResult(
                engine: .onscripter,
                subEngineDetail: "ONScripter V2 (nt2)",
                confidence: 0.94,
                resolvedRootURL: root,
                entryRelativePath: lowerMap["onscript.nt2"]?.lastPathComponent,
                suggestedTitle: root.lastPathComponent,
                recommendedBackend: .onscripterYuri
            )
        }
        let onsV1Markers = ["0.txt", "00.txt", "nscript.dat", "nscr_sec.dat", "arc.nsa", "arc.ns2"]
        if let onsHit = onsV1Markers.compactMap({ lowerMap[$0] }).first {
            let sniffedEncoding = sniffONSScriptEncoding(at: lowerMap["0.txt"] ?? lowerMap["00.txt"])
            return FingerprintResult(
                engine: .onscripter,
                subEngineDetail: "ONScripter / NScripter",
                confidence: 0.95,
                resolvedRootURL: root,
                entryRelativePath: onsHit.lastPathComponent,
                suggestedTitle: root.lastPathComponent,
                recommendedBackend: .onscripterYuri,
                suggestedEncoding: sniffedEncoding
            )
        }

        // 8. Ren'Py
        if let gameDir = lowerMap["game"], isDirectoryURL(gameDir, fm: fm) {
            let gameFiles = directoryEntries(at: gameDir, fm: fm)
            let hasRenpyFiles = gameFiles.contains {
                let ext = $0.pathExtension.lowercased()
                return ext == "rpa" || ext == "rpy" || ext == "rpyc"
            }
            if hasRenpyFiles {
                let isPy3 = fileExists(root.appendingPathComponent("renpy"), fm: fm) &&
                    fileExists(root.appendingPathComponent("lib/py3-mac-universal"), fm: fm)
                let sub = isPy3 ? "Ren'Py 8 (Python 3)" : "Ren'Py"
                let title = readRenpyOptionsTitle(gameDir: gameDir, fm: fm) ?? root.lastPathComponent
                return FingerprintResult(
                    engine: .renpy,
                    subEngineDetail: sub,
                    confidence: 0.95,
                    resolvedRootURL: root,
                    entryRelativePath: "game",
                    suggestedTitle: title,
                    recommendedBackend: .renpySDK
                )
            }
        }

        // 9. Flash (.swf)
        let swfFiles = rootEntries.filter { $0.pathExtension.lowercased() == "swf" }
        if !swfFiles.isEmpty && lowerMap["index.html"] == nil {
            let mainSWF = swfFiles.first { $0.deletingPathExtension().lastPathComponent.lowercased() == "main" } ?? swfFiles[0]
            return FingerprintResult(
                engine: .flash,
                subEngineDetail: "Adobe Flash (.swf)",
                confidence: 0.94,
                resolvedRootURL: root,
                entryRelativePath: mainSWF.lastPathComponent,
                suggestedTitle: mainSWF.deletingPathExtension().lastPathComponent,
                recommendedBackend: .ruffle
            )
        }

        // 10. HTML5 / Construct
        if let indexURL = lowerMap["index.html"] {
            let isC3 = fileExists(root.appendingPathComponent("scripts/c3runtime.js"), fm: fm)
            let isC2 = lowerMap["c2runtime.js"] != nil
            let detail = isC3 ? "Construct 3 (HTML5)" : (isC2 ? "Construct 2 (HTML5)" : "HTML5 Web Game")
            let title = readPackageJSONName(at: root, fm: fm)
                ?? readHTMLTitle(at: indexURL)
                ?? root.lastPathComponent
            return FingerprintResult(
                engine: .html5,
                subEngineDetail: detail,
                confidence: (isC2 || isC3) ? 0.95 : 0.85,
                resolvedRootURL: root,
                entryRelativePath: indexURL.lastPathComponent,
                suggestedTitle: title,
                recommendedBackend: .wkWebView
            )
        }

        // 11. Tier 3 Windows-native closed-source engines
        let primaryExeName = Self.pickPrimaryWindowsExecutable(in: root, fm: fm)?.lastPathComponent
        if lowerMap["data.wolf"] != nil || fileExists(root.appendingPathComponent("Data/BasicData"), fm: fm) {
            return windowsNativeResult(root: root, detail: "Wolf RPG Editor", entry: lowerMap["game.exe"]?.lastPathComponent ?? primaryExeName)
        }
        if lowerMap["root.pfs"] != nil {
            return windowsNativeResult(root: root, detail: "Artemis Engine (root.pfs)", entry: primaryExeName)
        }
        if lowerMap["scene.pck"] != nil || lowerMap["siglusengine.exe"] != nil {
            return windowsNativeResult(root: root, detail: "SiglusEngine", entry: lowerMap["siglusengine.exe"]?.lastPathComponent ?? primaryExeName)
        }
        if lowerMap["bgi.exe"] != nil || lowerMap["sysprg.arc"] != nil {
            return windowsNativeResult(root: root, detail: "BGI / Ethornell", entry: lowerMap["bgi.exe"]?.lastPathComponent ?? primaryExeName)
        }
        if rootEntries.contains(where: { $0.pathExtension.lowercased() == "ypf" }) {
            return windowsNativeResult(root: root, detail: "Yu-Ris Engine", entry: primaryExeName)
        }
        if lowerMap["cs2.exe"] != nil || (rootEntries.contains(where: { $0.pathExtension.lowercased() == "int" }) && primaryExeName != nil) {
            return windowsNativeResult(root: root, detail: "CatSystem2", entry: lowerMap["cs2.exe"]?.lastPathComponent ?? primaryExeName)
        }
        if lowerMap["unityplayer.dll"] != nil {
            return windowsNativeResult(root: root, detail: "Unity (Windows x86/x64)", entry: primaryExeName)
        }
        if let primaryExeName {
            return windowsNativeResult(root: root, detail: "Windows Executable (\(primaryExeName))", entry: primaryExeName, confidence: 0.75)
        }

        return nil
    }

    public static func pickPrimaryWindowsExecutable(in root: URL, fm: FileManager = .default) -> URL? {
        guard let entries = try? fm.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return nil
        }

        let folderStem = root.lastPathComponent.lowercased()
        let exes = entries.filter { $0.pathExtension.lowercased() == "exe" }
        guard !exes.isEmpty else { return nil }

        var best: (url: URL, score: Int)?
        for url in exes {
            let lowerName = url.lastPathComponent.lowercased()
            let stem = url.deletingPathExtension().lastPathComponent.lowercased()

            if hardSkipExeSubstrings.contains(where: { lowerName.contains($0) }) {
                continue
            }

            var score = 10
            if lowerName == "game.exe" {
                score = 100
            } else if lowerName == "siglusengine.exe" || lowerName == "bgi.exe" || lowerName == "cs2.exe" {
                score = 95
            } else if lowerName == "start.exe" {
                score = 90
            } else if stem == folderStem {
                score = 85
            } else if lowPriorityExeSubstrings.contains(where: { stem == $0 || lowerName.hasPrefix($0) }) {
                score = -50
            }

            if best == nil || score > best!.score {
                best = (url, score)
            }
        }
        return best?.url
    }

    private func windowsNativeResult(
        root: URL,
        detail: String,
        entry: String?,
        confidence: Double = 0.90
    ) -> FingerprintResult {
        FingerprintResult(
            engine: .windowsNative,
            subEngineDetail: detail,
            confidence: confidence,
            resolvedRootURL: root,
            entryRelativePath: entry,
            suggestedTitle: root.lastPathComponent,
            recommendedBackend: .microWine,
            suggestedEncoding: .shiftJIS,
            warnings: []
        )
    }

    private struct RPGMakerWebMeta {
        var title: String?
        var iconRelPath: String?
        var usesNativeNode: Bool
        var matchedModules: [String]
        var hasOggOnlyAudio: Bool = false
    }

    private func inspectRPGMakerWeb(
        baseDir: URL,
        rootDir: URL? = nil,
        prefix: String = "",
        isMZ: Bool,
        fm: FileManager
    ) -> RPGMakerWebMeta {
        let pkgRoot = rootDir ?? baseDir
        var title = readSystemJSONTitle(at: baseDir.appendingPathComponent("data/System.json"), fm: fm)
        if title == nil || title?.isEmpty == true {
            title = readPackageJSONName(at: pkgRoot, fm: fm) ?? readPackageJSONName(at: baseDir, fm: fm)
        }

        var iconRelPath: String?
        let iconCandidate = baseDir.appendingPathComponent("icon/icon.png")
        if fileExists(iconCandidate, fm: fm) {
            iconRelPath = "\(prefix)icon/icon.png"
        }

        let enabledPlugins = parseEnabledRPGMakerPlugins(at: baseDir.appendingPathComponent("js/plugins.js"), fm: fm)

        var matched: Set<String> = []
        let pluginsDir = baseDir.appendingPathComponent("js/plugins")
        if isDirectoryURL(pluginsDir, fm: fm) {
            for file in directoryEntries(at: pluginsDir, fm: fm) where file.pathExtension.lowercased() == "js" {
                let stem = file.deletingPathExtension().lastPathComponent
                if let enabledPlugins, !enabledPlugins.contains(stem) {
                    continue
                }
                if let size = (try? file.resourceValues(forKeys: [.fileSizeKey]))?.fileSize, size > 2 * 1024 * 1024 {
                    continue
                }
                guard let content = try? String(contentsOf: file, encoding: .utf8) else { continue }
                let codeOnly = stripJSComments(content)
                for mod in Self.highRiskNodeModules {
                    if codeOnly.contains("require('\(mod)')") || codeOnly.contains("require(\"\(mod)\")") {
                        matched.insert(mod)
                    }
                }
            }
        }

        var hasOggOnlyAudio = false
        if !isMZ && !fileExists(baseDir.appendingPathComponent("js/libs/vorbisdecoder.js"), fm: fm) {
            for sub in ["audio/bgm", "audio/se"] {
                let audioDir = baseDir.appendingPathComponent(sub)
                guard isDirectoryURL(audioDir, fm: fm) else { continue }
                let files = directoryEntries(at: audioDir, fm: fm)
                let hasOgg = files.contains { $0.pathExtension.lowercased() == "ogg" }
                let hasM4A = files.contains { $0.pathExtension.lowercased() == "m4a" }
                if hasOgg && !hasM4A {
                    hasOggOnlyAudio = true
                    break
                }
            }
        }

        return RPGMakerWebMeta(
            title: title,
            iconRelPath: iconRelPath,
            usesNativeNode: !matched.isEmpty,
            matchedModules: matched.sorted(),
            hasOggOnlyAudio: hasOggOnlyAudio
        )
    }

    private func parseEnabledRPGMakerPlugins(at url: URL, fm: FileManager) -> Set<String>? {
        guard fm.fileExists(atPath: url.path),
              let content = try? String(contentsOf: url, encoding: .utf8),
              let regex = Self.enabledPluginRegex else {
            return nil
        }
        // Only treat plugins.js as authoritative if it actually looks like an RPG Maker plugin manifest.
        guard content.contains("$plugins") else { return nil }
        var enabled: Set<String> = []
        let matches = regex.matches(in: content, range: NSRange(content.startIndex..., in: content))
        for match in matches {
            guard match.numberOfRanges >= 2,
                  let range = Range(match.range(at: 1), in: content) else { continue }
            enabled.insert(String(content[range]))
        }
        return enabled
    }

    private func stripJSComments(_ source: String) -> String {
        var result = source
        if let block = Self.jsBlockCommentRegex {
            result = block.stringByReplacingMatches(in: result, range: NSRange(result.startIndex..., in: result), withTemplate: " ")
        }
        if let line = Self.jsLineCommentRegex {
            result = line.stringByReplacingMatches(in: result, range: NSRange(result.startIndex..., in: result), withTemplate: "")
        }
        return result
    }

    private func readSystemJSONTitle(at url: URL, fm: FileManager) -> String? {
        guard fm.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let title = obj["gameTitle"] as? String else {
            return nil
        }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func readPackageJSONName(at dir: URL, fm: FileManager) -> String? {
        let pkg = dir.appendingPathComponent("package.json")
        guard fm.fileExists(atPath: pkg.path),
              let data = try? Data(contentsOf: pkg),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let name = obj["name"] as? String else {
            return nil
        }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func readHTMLTitle(at url: URL) -> String? {
        guard let html = try? String(contentsOf: url, encoding: .utf8),
              let regex = Self.htmlTitleRegex,
              let match = regex.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
              match.numberOfRanges >= 2,
              let range = Range(match.range(at: 1), in: html) else {
            return nil
        }
        let title = String(html[range]).trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? nil : title
    }

    private func readRenpyOptionsTitle(gameDir: URL, fm: FileManager) -> String? {
        let optionsURL = gameDir.appendingPathComponent("options.rpy")
        guard fm.fileExists(atPath: optionsURL.path),
              let content = try? String(contentsOf: optionsURL, encoding: .utf8) else {
            return nil
        }
        guard let regex = Self.renpyNameRegex,
              let match = regex.firstMatch(in: content, range: NSRange(content.startIndex..., in: content)),
              match.numberOfRanges >= 2,
              let range = Range(match.range(at: 1), in: content) else {
            return nil
        }
        let title = String(content[range]).trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? nil : title
    }

    private func sniffONSScriptEncoding(at scriptURL: URL?) -> TextEncodingPreference {
        guard let scriptURL,
              let data = try? Data(contentsOf: scriptURL, options: [.mappedIfSafe]) else {
            return .auto
        }
        let sample = data.prefix(8192)
        if !sample.contains(where: { $0 >= 0x80 }) {
            return .auto
        }
        if String(data: sample, encoding: .utf8) != nil {
            return .utf8
        }
        if let sjis = String(data: sample, encoding: .shiftJIS),
           sjis.unicodeScalars.contains(where: { (0x3040...0x30FF).contains($0.value) }) {
            return .shiftJIS
        }
        let gbkEnc = String.Encoding(
            rawValue: CFStringConvertEncodingToNSStringEncoding(
                CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)
            )
        )
        if String(data: sample, encoding: gbkEnc) != nil {
            return .gbk
        }
        return .shiftJIS
    }

    private func readINIValue(at url: URL, key: String) -> String? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let text = decodeTextHeuristically(data)
        for line in text.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.lowercased().hasPrefix(key.lowercased() + "=") {
                let value = String(trimmed.dropFirst(key.count + 1)).trimmingCharacters(in: .whitespacesAndNewlines)
                return value.isEmpty ? nil : value
            }
        }
        return nil
    }

    private func decodeTextHeuristically(_ data: Data) -> String {
        if let utf8 = String(data: data, encoding: .utf8) {
            return utf8
        }
        let gbkEncoding = String.Encoding(
            rawValue: CFStringConvertEncodingToNSStringEncoding(
                CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)
            )
        )
        let sjis = String(data: data, encoding: .shiftJIS)
        let gbk = String(data: data, encoding: gbkEncoding)

        if let sjis {
            let sjisScalars = sjis.unicodeScalars
            let hasKana = sjisScalars.contains { (0x3040...0x30FF).contains($0.value) }
            if hasKana {
                return sjis
            }
            let hasHalfwidthKatakana = sjisScalars.contains { (0xFF61...0xFF9F).contains($0.value) }
            if hasHalfwidthKatakana, let gbk {
                return gbk
            }
        }
        if let gbk {
            let hasCJKOrFullwidth = gbk.unicodeScalars.contains {
                (0x4E00...0x9FFF).contains($0.value) || (0xFF00...0xFF60).contains($0.value)
            }
            if hasCJKOrFullwidth || sjis == nil {
                return gbk
            }
        }
        if let sjis {
            return sjis
        }
        return String(decoding: data, as: UTF8.self)
    }

    private func collectNonRGSSDLLNames(at root: URL, fm: FileManager) -> [String] {
        var names: [String] = []
        for entry in directoryEntries(at: root, fm: fm) where entry.pathExtension.lowercased() == "dll" {
            let lower = entry.lastPathComponent.lowercased()
            if !lower.hasPrefix("rgss") {
                names.append(entry.lastPathComponent)
            }
        }
        let systemDir = root.appendingPathComponent("System")
        if isDirectoryURL(systemDir, fm: fm) {
            for entry in directoryEntries(at: systemDir, fm: fm) where entry.pathExtension.lowercased() == "dll" {
                let lower = entry.lastPathComponent.lowercased()
                if !lower.hasPrefix("rgss") {
                    names.append("System/\(entry.lastPathComponent)")
                }
            }
        }
        return names
    }

    private func collectDLLNames(at root: URL, fm: FileManager) -> [String] {
        var names: [String] = []
        for entry in directoryEntries(at: root, fm: fm) where entry.pathExtension.lowercased() == "dll" {
            names.append(entry.lastPathComponent)
        }
        let pluginDir = root.appendingPathComponent("plugin")
        if isDirectoryURL(pluginDir, fm: fm) {
            for entry in directoryEntries(at: pluginDir, fm: fm) where entry.pathExtension.lowercased() == "dll" {
                names.append("plugin/\(entry.lastPathComponent)")
            }
        }
        return names
    }

    private func directoryEntries(at url: URL, fm: FileManager) -> [URL] {
        (try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])) ?? []
    }

    private func visibleSubdirectories(at url: URL, fm: FileManager) -> [URL] {
        directoryEntries(at: url, fm: fm).filter {
            (try? $0.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
        }
    }

    private func visibleRegularFiles(at url: URL, fm: FileManager) -> [URL] {
        directoryEntries(at: url, fm: fm).filter {
            (try? $0.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory != true
        }
    }

    private func fileExists(_ url: URL, fm: FileManager) -> Bool {
        fm.fileExists(atPath: url.path)
    }

    private func isDirectoryURL(_ url: URL, fm: FileManager) -> Bool {
        var isDir: ObjCBool = false
        return fm.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue
    }
}
