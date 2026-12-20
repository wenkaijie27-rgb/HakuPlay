import Foundation

public struct ResolvedRuntime: Sendable, Hashable {
    public let descriptor: RuntimeDescriptor
    public let executableURL: URL?
    public let sourceDescription: String
    public let installedVersion: String?
    public let diskSizeBytes: Int64
    public let isManagedByHakuPlay: Bool
    public let revealURL: URL?

    public var isAvailable: Bool {
        descriptor.isBuiltIn || executableURL != nil
    }

    public func localizedSourceDescription(_ lang: AppLanguage) -> String {
        switch sourceDescription {
        case "Built-in":
            return L10n.t("内置", "Built-in", lang)
        case "HakuPlay Managed":
            return L10n.t("\(PlayfolioBrand.name) 已托管", "\(PlayfolioBrand.name) Managed", lang)
        case "Custom Path":
            return L10n.t("自定义路径", "Custom Path", lang)
        case "Detected on Mac":
            return L10n.t("已检测本地安装", "Detected on Mac", lang)
        case "Not Installed":
            return L10n.t("未安装", "Not Installed", lang)
        default:
            return sourceDescription
        }
    }

    public init(
        descriptor: RuntimeDescriptor,
        executableURL: URL?,
        sourceDescription: String,
        installedVersion: String? = nil,
        diskSizeBytes: Int64 = 0,
        isManagedByHakuPlay: Bool = false,
        revealURL: URL? = nil
    ) {
        self.descriptor = descriptor
        self.executableURL = executableURL
        self.sourceDescription = sourceDescription
        self.installedVersion = installedVersion
        self.diskSizeBytes = diskSizeBytes
        self.isManagedByHakuPlay = isManagedByHakuPlay
        self.revealURL = revealURL
    }
}

public struct RuntimeRegistry: Sendable {
    public let runtimesRootURL: URL

    public init(runtimesRootURL: URL? = nil) {
        if let runtimesRootURL {
            self.runtimesRootURL = runtimesRootURL
        } else {
            self.runtimesRootURL = SaveManager().runtimesRootURL
        }
    }

    public static let descriptors: [RuntimeDescriptor] = [
        RuntimeDescriptor(
            id: .wkWebView,
            name: "Playfolio WebRuntime (WKWebView)",
            description: "Built-in WebKit runtime with synchronous Node fs/path/nw shims, MTool dictionary hook, trainer, and speed control. Runs RPG Maker MV/MZ, TyranoScript, Construct, and HTML5 with zero extra disk footprint.",
            license: "MIT (Apple WebKit)",
            homepageURL: "https://webkit.org",
            releasesURL: "",
            supportedEngines: [.rpgMakerMV, .rpgMakerMZ, .tyrano, .html5],
            isBuiltIn: true,
            appleSiliconNative: true,
            intelSupported: true,
            executableNames: [],
            knownAppBundlePaths: []
        ),
        RuntimeDescriptor(
            id: .easyRPG,
            name: "EasyRPG Player",
            description: "Native C++ reimplementation for RPG Maker 2000 & 2003 games with scaling, controller support, and clean save isolation.",
            license: "GPL-3.0",
            homepageURL: "https://easyrpg.org",
            releasesURL: "https://easyrpg.org/player/downloads/#release-macos",
            supportedEngines: [.rpgMaker2k],
            isBuiltIn: false,
            appleSiliconNative: true,
            intelSupported: true,
            executableNames: ["easyrpg-player", "EasyRPG Player"],
            knownAppBundlePaths: [
                "/Applications/EasyRPG Player.app",
                "/Applications/EasyRPG Player.app/Contents/MacOS/EasyRPG Player"
            ]
        ),
        RuntimeDescriptor(
            id: .mkxpZ,
            name: "mkxp-z",
            description: "Hardware-accelerated native Ruby RGSS1/2/3 player for RPG Maker XP, VX, and VX Ace on Apple Silicon & Intel.",
            license: "GPL-2.0",
            homepageURL: "https://github.com/mkxp-z/mkxp-z",
            releasesURL: "https://github.com/mkxp-z/mkxp-z/releases",
            supportedEngines: [.rpgMakerRGSS],
            isBuiltIn: false,
            appleSiliconNative: true,
            intelSupported: true,
            executableNames: ["mkxp-z", "bundle_mkxp-z", "Z"],
            knownAppBundlePaths: [
                "/Applications/mkxp-z.app",
                "/Applications/mkxp-z.app/Contents/MacOS/mkxp-z",
                "/Applications/mkxp-z.app/Contents/MacOS/Z"
            ]
        ),
        RuntimeDescriptor(
            id: .kirikiriSDL2,
            name: "KirikiriSDL2",
            description: "Modern SDL2 cross-platform port of KiriKiri2/Z for .xp3 visual novels without Windows-only DLL plugins.",
            license: "Modified BSD / GPL-compatible",
            homepageURL: "https://github.com/krkrsdl2/krkrsdl2",
            releasesURL: "https://github.com/krkrsdl2/krkrsdl2/releases",
            supportedEngines: [.kirikiri],
            isBuiltIn: false,
            appleSiliconNative: true,
            intelSupported: true,
            executableNames: ["krkrsdl2", "kirikiri", "KirikiriSDL2"],
            knownAppBundlePaths: [
                "/Applications/KirikiriSDL2.app",
                "/Applications/krkrsdl2.app"
            ]
        ),
        RuntimeDescriptor(
            id: .onscripterYuri,
            name: "ONScripter-Yuri",
            description: "Enhanced SDL2 ONScripter branch supporting UTF-8/Shift-JIS/GBK scripts, scaling filters, and high-DPI macOS displays.",
            license: "GPL-2.0",
            homepageURL: "https://github.com/YuriSizuku/OnscripterYuri",
            releasesURL: "https://github.com/YuriSizuku/OnscripterYuri/releases",
            supportedEngines: [.onscripter],
            isBuiltIn: false,
            appleSiliconNative: true,
            intelSupported: true,
            executableNames: ["onsyuri", "onscripter-yuri", "onscripter"],
            knownAppBundlePaths: [
                "/Applications/ONScripter-Yuri.app",
                "/Applications/onsyuri.app"
            ]
        ),
        RuntimeDescriptor(
            id: .ruffle,
            name: "Ruffle",
            description: "Memory-safe Rust Adobe Flash (.swf) emulator running natively on macOS Metal.",
            license: "MIT / Apache-2.0",
            homepageURL: "https://ruffle.rs",
            releasesURL: "https://ruffle.rs/#downloads",
            supportedEngines: [.flash],
            isBuiltIn: false,
            appleSiliconNative: true,
            intelSupported: true,
            executableNames: ["ruffle", "ruffle_desktop"],
            knownAppBundlePaths: [
                "/Applications/Ruffle.app",
                "/Applications/Ruffle.app/Contents/MacOS/ruffle"
            ]
        ),
        RuntimeDescriptor(
            id: .renpySDK,
            name: "Ren'Py SDK (Tier 2)",
            description: "Modular Ren'Py runtime environment for Python 2/3 visual novels.",
            license: "MIT / LGPL",
            homepageURL: "https://www.renpy.org",
            releasesURL: "https://www.renpy.org/latest.html",
            supportedEngines: [.renpy],
            isBuiltIn: false,
            appleSiliconNative: true,
            intelSupported: true,
            executableNames: ["renpy.sh", "renpy"],
            knownAppBundlePaths: [
                "/Applications/renpy.app"
            ]
        ),
        RuntimeDescriptor(
            id: .nwjs,
            name: "NW.js (Tier 2 Fallback)",
            description: "Optional Chromium + Node.js runtime for RPG Maker MV/MZ games that depend on native Node modules (child_process, ffi-napi, greenworks).",
            license: "MIT",
            homepageURL: "https://nwjs.io",
            releasesURL: "https://nwjs.io/downloads/",
            supportedEngines: [.rpgMakerMV, .rpgMakerMZ, .tyrano, .html5],
            isBuiltIn: false,
            appleSiliconNative: true,
            intelSupported: true,
            executableNames: ["nwjs", "nw"],
            knownAppBundlePaths: [
                "/Applications/nwjs.app",
                "/Applications/nwjs.app/Contents/MacOS/nwjs"
            ]
        ),
        RuntimeDescriptor(
            id: .microWine,
            name: "Micro-Wine (CrossOver 23.7 wine32on64)",
            description: "Self-contained CrossOver 23.7.1 Wine (wine32on64 + 64-bit + all macOS dylibs) with auto zh_CN/ja_JP locale, CJK fonts & optional DXMT Metal for KiriKiri2 DLLs, RGSS Win32API, Wolf RPG, Artemis, Siglus, BGI, Yu-Ris, and Unity.",
            license: "LGPL-2.1",
            homepageURL: "https://github.com/Heroic-Games-Launcher/wine-crossover",
            releasesURL: "https://github.com/Heroic-Games-Launcher/wine-crossover/releases",
            supportedEngines: [.windowsNative, .kirikiri, .rpgMakerRGSS, .rpgMaker2k, .rpgMakerMV, .rpgMakerMZ, .onscripter],
            isBuiltIn: false,
            appleSiliconNative: true,
            intelSupported: true,
            executableNames: ["wine", "wine64"],
            knownAppBundlePaths: [
                "/Applications/Wine Crossover.app/Contents/Resources/wine/bin/wine",
                "/Applications/Wine Staging.app/Contents/Resources/wine/bin/wine",
                "/Applications/Wine Stable.app/Contents/Resources/wine/bin/wine",
                "/Applications/Wine Devel.app/Contents/Resources/wine/bin/wine",
                "/Applications/CrossOver.app/Contents/SharedSupport/CrossOver/bin/wine"
            ]
        )
    ]

    public func descriptor(for backend: RuntimeBackend) -> RuntimeDescriptor {
        Self.descriptors.first { $0.id == backend } ?? Self.descriptors[0]
    }

    public func resolveAll(
        customPaths: [RuntimeBackend: String] = [:],
        forceRecalculateSizes: Bool = false
    ) -> [ResolvedRuntime] {
        Self.descriptors.map {
            resolve(
                $0.id,
                customPath: customPaths[$0.id],
                includeDiskSize: true,
                forceRecalculateSize: forceRecalculateSizes
            )
        }
    }

    public func resolve(
        _ backend: RuntimeBackend,
        customPath: String? = nil,
        includeDiskSize: Bool = true,
        forceRecalculateSize: Bool = false
    ) -> ResolvedRuntime {
        let desc = descriptor(for: backend)
        if desc.isBuiltIn {
            return ResolvedRuntime(descriptor: desc, executableURL: nil, sourceDescription: "Built-in", installedVersion: "Built-in")
        }

        let fm = FileManager.default
        let storage = RuntimeStorageManager(runtimesRootURL: runtimesRootURL)

        // 1. User-configured custom path
        if let customPath, !customPath.isEmpty, let exe = resolveExecutable(atPath: customPath, descriptor: desc, fm: fm) {
            let base = ResolvedRuntime(descriptor: desc, executableURL: exe, sourceDescription: "Custom Path")
            return ResolvedRuntime(
                descriptor: desc,
                executableURL: exe,
                sourceDescription: "Custom Path",
                revealURL: storage.revealURL(for: base)
            )
        }

        // 2. Managed runtime directory ~/Library/Application Support/HakuPlay/Runtimes/<backend>/
        let managedDir = runtimesRootURL.appendingPathComponent(backend.rawValue, isDirectory: true)
        if fm.fileExists(atPath: managedDir.path) {
            if let found = findExecutable(inside: managedDir, descriptor: desc, fm: fm) {
                let manifest = storage.readManifest(for: backend)
                let size: Int64 = {
                    guard includeDiskSize else { return 0 }
                    if !forceRecalculateSize, let cached = manifest?.diskSizeBytes {
                        return cached
                    }
                    return storage.directorySizeBytes(at: managedDir)
                }()
                let base = ResolvedRuntime(descriptor: desc, executableURL: found, sourceDescription: "HakuPlay Managed")
                return ResolvedRuntime(
                    descriptor: desc,
                    executableURL: found,
                    sourceDescription: "HakuPlay Managed",
                    installedVersion: manifest?.version ?? "Installed",
                    diskSizeBytes: size,
                    isManagedByHakuPlay: true,
                    revealURL: storage.revealURL(for: base)
                )
            }
        }

        // 3. Known /Applications paths
        for candidate in desc.knownAppBundlePaths {
            if let exe = resolveExecutable(atPath: candidate, descriptor: desc, fm: fm) {
                let base = ResolvedRuntime(descriptor: desc, executableURL: exe, sourceDescription: "Applications")
                return ResolvedRuntime(
                    descriptor: desc,
                    executableURL: exe,
                    sourceDescription: "Applications",
                    revealURL: storage.revealURL(for: base)
                )
            }
        }

        // 4. Homebrew / PATH binaries
        let binDirs = ["/opt/homebrew/bin", "/usr/local/bin"]
        for dir in binDirs {
            for name in desc.executableNames {
                let path = "\(dir)/\(name)"
                if fm.isExecutableFile(atPath: path) {
                    let exe = URL(fileURLWithPath: path)
                    return ResolvedRuntime(
                        descriptor: desc,
                        executableURL: exe,
                        sourceDescription: "Homebrew / PATH",
                        revealURL: exe
                    )
                }
            }
        }

        return ResolvedRuntime(descriptor: desc, executableURL: nil, sourceDescription: "Not Installed")
    }

    public func resolveExecutable(insideDirectory directory: URL, backend: RuntimeBackend) -> URL? {
        let desc = descriptor(for: backend)
        return resolveExecutable(atPath: directory.path, descriptor: desc, fm: FileManager.default)
    }

    private func resolveExecutable(atPath path: String, descriptor: RuntimeDescriptor, fm: FileManager) -> URL? {
        let url = URL(fileURLWithPath: path)
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { return nil }

        if !isDir.boolValue && fm.isExecutableFile(atPath: url.path) {
            return url
        }

        if url.pathExtension.lowercased() == "app" {
            // For Wine .app bundles (CrossOver wswine.bundle, Gcenx Wine Staging/Stable), prefer CLI wine binaries
            if descriptor.id == .microWine {
                let wineBundleCandidates = [
                    "wswine.bundle/bin/wine",
                    "wswine.bundle/bin/wine64",
                    "Contents/Resources/wine/bin/wine",
                    "Contents/Resources/wine/bin/wine64",
                    "Contents/SharedSupport/CrossOver/bin/wine"
                ]
                for rel in wineBundleCandidates {
                    let candidate = url.appendingPathComponent(rel)
                    if fm.isExecutableFile(atPath: candidate.path) {
                        return candidate
                    }
                }
            }

            let macOSDir = url.appendingPathComponent("Contents/MacOS", isDirectory: true)
            // 1. Prefer Info.plist CFBundleExecutable
            let infoPlist = url.appendingPathComponent("Contents/Info.plist")
            if let plistData = try? Data(contentsOf: infoPlist),
               let dict = try? PropertyListSerialization.propertyList(from: plistData, format: nil) as? [String: Any],
               let cfExe = dict["CFBundleExecutable"] as? String,
               !cfExe.isEmpty {
                let candidate = macOSDir.appendingPathComponent(cfExe)
                if fm.isExecutableFile(atPath: candidate.path) {
                    return candidate
                }
            }
            // 2. Match known executableNames inside Contents/MacOS
            if let files = try? fm.contentsOfDirectory(at: macOSDir, includingPropertiesForKeys: nil) {
                if let preferred = files.first(where: { file in
                    descriptor.executableNames.contains { $0.caseInsensitiveCompare(file.lastPathComponent) == .orderedSame } &&
                    fm.isExecutableFile(atPath: file.path)
                }) {
                    return preferred
                }
                if let firstExe = files.first(where: { fm.isExecutableFile(atPath: $0.path) }) {
                    return firstExe
                }
            }
        }

        if isDir.boolValue {
            return findExecutable(inside: url, descriptor: descriptor, fm: fm)
        }
        return nil
    }

    private func findExecutable(inside directory: URL, descriptor: RuntimeDescriptor, fm: FileManager, depth: Int = 0) -> URL? {
        guard depth <= 3,
              let items = try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else {
            return nil
        }
        if descriptor.id == .microWine {
            let directCandidates = [
                directory.appendingPathComponent("Contents/Resources/wine/bin/wine"),
                directory.appendingPathComponent("Contents/Resources/wine/bin/wine64"),
                directory.appendingPathComponent("Contents/SharedSupport/CrossOver/bin/wine"),
                directory.appendingPathComponent("wswine.bundle/bin/wine"),
                directory.appendingPathComponent("wswine.bundle/bin/wine64")
            ]
            for candidate in directCandidates where fm.isExecutableFile(atPath: candidate.path) {
                return candidate
            }
            // Handle non-.app depth-4 bundles such as Wine-Crossover-23.7.1-1/Contents/Resources/wine/bin/wine
            if depth == 0 {
                for item in items {
                    let nestedCandidates = [
                        item.appendingPathComponent("Contents/Resources/wine/bin/wine"),
                        item.appendingPathComponent("Contents/Resources/wine/bin/wine64"),
                        item.appendingPathComponent("Contents/SharedSupport/CrossOver/bin/wine"),
                        item.appendingPathComponent("bin/wine"),
                        item.appendingPathComponent("bin/wine64")
                    ]
                    for candidate in nestedCandidates where fm.isExecutableFile(atPath: candidate.path) {
                        return candidate
                    }
                }
            }
        }
        for name in descriptor.executableNames {
            if let direct = items.first(where: {
                $0.lastPathComponent.caseInsensitiveCompare(name) == .orderedSame && fm.isExecutableFile(atPath: $0.path)
            }) {
                var isDir: ObjCBool = false
                if fm.fileExists(atPath: direct.path, isDirectory: &isDir), !isDir.boolValue {
                    return direct
                }
            }
        }
        for item in items where item.pathExtension.lowercased() == "app" {
            if let exe = resolveExecutable(atPath: item.path, descriptor: descriptor, fm: fm) {
                return exe
            }
        }
        for item in items {
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: item.path, isDirectory: &isDir), isDir.boolValue {
                if let nested = findExecutable(inside: item, descriptor: descriptor, fm: fm, depth: depth + 1) {
                    return nested
                }
            }
        }
        return nil
    }
}
