import Foundation

public struct ReleaseAsset: Sendable, Hashable, Codable {
    public let name: String
    public let downloadURL: URL
    public let sizeBytes: Int64

    public init(name: String, downloadURL: URL, sizeBytes: Int64 = 0) {
        self.name = name
        self.downloadURL = downloadURL
        self.sizeBytes = sizeBytes
    }
}

public struct ResolvedReleaseInfo: Sendable, Hashable {
    public let version: String
    public let asset: ReleaseAsset

    public init(version: String, asset: ReleaseAsset) {
        self.version = version
        self.asset = asset
    }
}

public enum RuntimeInstallState: Sendable, Hashable {
    case idle
    case fetchingMetadata
    case downloading(progress: Double, detail: String)
    case extracting
    case installed(URL)
    case failed(String)

    public var isInProgress: Bool {
        switch self {
        case .fetchingMetadata, .downloading, .extracting:
            return true
        case .idle, .installed, .failed:
            return false
        }
    }
}

public enum RuntimeInstallError: LocalizedError, Sendable {
    case unsupportedBackend(RuntimeBackend)
    case noMatchingMacOSAsset(RuntimeBackend)
    case downloadFailed(String)
    case extractionFailed(String)
    case executableNotFoundAfterInstall(RuntimeBackend)

    public var errorDescription: String? {
        switch self {
        case .unsupportedBackend(let b):
            return "\(b.displayName) does not support automated installation yet."
        case .noMatchingMacOSAsset(let b):
            return "Could not find a compatible macOS release asset for \(b.displayName)."
        case .downloadFailed(let msg):
            return "Download failed: \(msg)"
        case .extractionFailed(let msg):
            return "Extraction failed: \(msg)"
        case .executableNotFoundAfterInstall(let b):
            return "Installed package did not contain a runnable executable for \(b.displayName)."
        }
    }
}

public enum RuntimeInstallCatalog {
    private static let nightlyLinkRegex = try? NSRegularExpression(pattern: #"href="(https://nightly\.link/[^"]+\.zip)""#)
    private static let renpySDKRegex = try? NSRegularExpression(pattern: #"https://www\.renpy\.org/dl/[^"'\s]+-sdk\.zip"#)
    private static let easyRPGVersionRegex = try? NSRegularExpression(pattern: #"easyrpg-player-(\d+\.\d+(?:\.\d+)*)"#)
    private static let mkxpVersionRegex = try? NSRegularExpression(pattern: #"(dev-[a-f0-9]+)"#)
    private static let renpyVersionRegex = try? NSRegularExpression(pattern: #"renpy-([0-9.]+)-sdk"#)
    private static let githubExpandedAssetsRegex = try? NSRegularExpression(pattern: #"src="(https://github\.com/[^"]+/releases/expanded_assets/[^"]+)""#)
    private static let githubDownloadLinkRegex = try? NSRegularExpression(pattern: #"href="(/[^"]+/releases/download/[^"]+)""#)
    private static let wineCXLinkRegex = try? NSRegularExpression(pattern: #"href="(/[^"]+/releases/download/[^"]*WS12WineCX([0-9]+(?:\.[0-9]+)*)(?:_([0-9]+))?\.tar\.xz)""#)

    public static func canAutoInstall(_ backend: RuntimeBackend) -> Bool {
        switch backend {
        case .easyRPG, .mkxpZ, .kirikiriSDL2, .onscripterYuri, .ruffle, .nwjs, .renpySDK, .microWine:
            return true
        case .wkWebView:
            return false
        }
    }

    public static func selectBestAsset(
        from assets: [ReleaseAsset],
        backend: RuntimeBackend,
        preferARM64: Bool
    ) -> ReleaseAsset? {
        let supportedExts = [".dmg", ".zip", ".tar.gz", ".tgz", ".tar.xz"]
        let nonMacRejects = [
            "win32", "win64", "windows", ".exe", ".msi",
            "linux", "ubuntu", "debian", "freebsd", "raspbian", "appimage", ".deb", ".rpm",
            "android", ".apk", "ios", "switch", "vita", "3ds", "wii", "psp", "web", "wasm", ".nro",
            ".sha256", ".sig", ".asc", ".txt", ".json", "source", "src", "tp_stub"
        ]

        var best: (asset: ReleaseAsset, score: Int)?

        for asset in assets {
            let lower = asset.name.lowercased()
            let isRawDarwinBinary = lower.hasSuffix("_darwin") || lower.hasSuffix("-darwin")
            let hasSupportedArchiveExt = supportedExts.contains { lower.hasSuffix($0) }
            guard hasSupportedArchiveExt || isRawDarwinBinary else { continue }
            if nonMacRejects.contains(where: { lower.contains($0) }) { continue }

            let isMac = lower.contains("mac") || lower.contains("osx") || lower.contains("darwin") || lower.contains("apple") || lower.contains("universal") || (backend == .renpySDK && lower.contains("-sdk.zip")) || (backend == .microWine && lower.contains("wine-crossover"))
            guard isMac || lower.contains("arm64") || lower.contains("aarch64") || lower.contains("x86_64") else { continue }

            var score = 10
            if lower.contains("mac") || lower.contains("darwin") || lower.contains("osx") {
                score += 20
            }
            if lower.contains("universal") {
                score += 24
            }
            if lower.contains(".app") || lower.contains("appbundle") {
                score += 12
            }

            if preferARM64 {
                if lower.contains("arm64") || lower.contains("aarch64") || lower.contains("apple-silicon") {
                    score += 36
                } else if lower.contains("x86_64") || lower.contains("x64") || lower.contains("intel") {
                    // Wine WoW64 macOS builds ship as x64 and run via Rosetta 2 on Apple Silicon
                    score += (backend == .microWine ? 20 : 4)
                }
            } else {
                if lower.contains("x86_64") || lower.contains("x64") || lower.contains("intel") {
                    score += 36
                } else if lower.contains("arm64") || lower.contains("aarch64") || lower.contains("apple-silicon") {
                    continue
                }
            }

            if lower.hasSuffix(".zip") {
                score += 8
            } else if lower.hasSuffix(".dmg") {
                score += 6
            } else if lower.hasSuffix(".tar.gz") || lower.hasSuffix(".tgz") || lower.hasSuffix(".tar.xz") {
                score += 4
            } else if isRawDarwinBinary {
                score += 4
            }

            if lower.contains("dsym") || lower.contains("debug") || lower.contains("symbols") || lower.contains("standalone") {
                score -= 10
            }
            if backend == .renpySDK && lower.contains("sdk") {
                score += 20
            }
            if backend == .microWine {
                if lower.contains("wine-crossover") {
                    score += 90
                } else if lower.contains("wine-staging") {
                    score += 40
                } else if lower.contains("wine-stable") {
                    score += 30
                } else if lower.contains("wine-devel") {
                    score += 15
                }
            }

            if best == nil || score > best!.score {
                best = (asset, score)
            }
        }

        return best?.asset
    }

    // MARK: - Live Latest Release Resolution (Shared by Installer & UpdateChecker)

    public static func resolveLatestRelease(
        for backend: RuntimeBackend,
        preferARM64: Bool
    ) async throws -> ResolvedReleaseInfo {
        switch backend {
        case .easyRPG:
            guard let url = URL(string: "https://ci.easyrpg.org/downloads/macos/EasyRPG-Player-macos.app.zip") else {
                throw RuntimeInstallError.noMatchingMacOSAsset(backend)
            }
            let ver = (try? await fetchEasyRPGVersionTag()) ?? "latest"
            return ResolvedReleaseInfo(
                version: ver,
                asset: ReleaseAsset(name: "EasyRPG-Player-macos.app.zip", downloadURL: url)
            )

        case .mkxpZ:
            let pageHTML = try await fetchText("https://nightly.link/mkxp-z/mkxp-z/workflows/autobuild/dev")
            let matches = regexCaptureGroups(in: pageHTML, regex: nightlyLinkRegex)
            let assets = matches.compactMap { urlStr -> ReleaseAsset? in
                guard let url = URL(string: urlStr) else { return nil }
                return ReleaseAsset(name: url.lastPathComponent, downloadURL: url)
            }
            guard let best = selectBestAsset(from: assets, backend: backend, preferARM64: preferARM64) else {
                throw RuntimeInstallError.noMatchingMacOSAsset(backend)
            }
            let version = extractMkxpVersion(from: best.name) ?? "dev-latest"
            return ResolvedReleaseInfo(version: version, asset: best)

        case .kirikiriSDL2:
            return try await fetchGitHubWebRelease(
                repo: "krkrsdl2/krkrsdl2",
                backend: backend,
                preferARM64: preferARM64
            )

        case .onscripterYuri:
            return try await fetchGitHubWebRelease(
                repo: "YuriSizuku/OnscripterYuri",
                backend: backend,
                preferARM64: preferARM64
            )

        case .ruffle:
            return try await fetchGitHubWebRelease(
                repo: "ruffle-rs/ruffle",
                backend: backend,
                preferARM64: preferARM64
            )

        case .microWine:
            if let cx = try? await fetchGitHubWebRelease(
                repo: "Heroic-Games-Launcher/wine-crossover",
                backend: backend,
                preferARM64: preferARM64
            ) {
                return cx
            }
            if let mirror = try? await fetchGitHubWebRelease(
                repo: "jfuruness/wine-crossover-mac",
                backend: backend,
                preferARM64: preferARM64
            ) {
                return mirror
            }
            return try await fetchGitHubWebRelease(
                repo: "Gcenx/macOS_Wine_builds",
                backend: backend,
                preferARM64: preferARM64
            )

        case .nwjs:
            let data = try await fetchData("https://nwjs.io/versions.json")
            guard let asset = parseNWJSDownloadURL(versionsJSON: data, preferARM64: preferARM64),
                  let ver = parseNWJSStableVersion(versionsJSON: data) else {
                throw RuntimeInstallError.noMatchingMacOSAsset(backend)
            }
            return ResolvedReleaseInfo(version: ver, asset: asset)

        case .renpySDK:
            let html = try await fetchText("https://www.renpy.org/latest.html")
            guard let asset = parseRenpySDKAsset(latestHTML: html) else {
                throw RuntimeInstallError.noMatchingMacOSAsset(backend)
            }
            let ver = extractRenpyVersion(from: asset.name) ?? "latest"
            return ResolvedReleaseInfo(version: ver, asset: asset)

        case .wkWebView:
            throw RuntimeInstallError.unsupportedBackend(backend)
        }
    }

    public static func parseNWJSStableVersion(versionsJSON: Data) -> String? {
        guard let obj = try? JSONSerialization.jsonObject(with: versionsJSON) as? [String: Any],
              let stable = obj["stable"] as? String,
              !stable.isEmpty else {
            return nil
        }
        return stable
    }

    public static func parseNWJSDownloadURL(versionsJSON: Data, preferARM64: Bool) -> ReleaseAsset? {
        guard let stable = parseNWJSStableVersion(versionsJSON: versionsJSON) else {
            return nil
        }
        let arch = preferARM64 ? "arm64" : "x64"
        let fileName = "nwjs-\(stable)-osx-\(arch).zip"
        guard let url = URL(string: "https://dl.nwjs.io/\(stable)/\(fileName)") else { return nil }
        return ReleaseAsset(name: fileName, downloadURL: url)
    }

    public static func parseWineCXAsset(from expandedAssetsHTML: String) -> ResolvedReleaseInfo? {
        guard let regex = wineCXLinkRegex else { return nil }
        let matches = regex.matches(in: expandedAssetsHTML, range: NSRange(expandedAssetsHTML.startIndex..., in: expandedAssetsHTML))
        var best: (tuple: [Int], release: ResolvedReleaseInfo)?

        for match in matches {
            guard match.numberOfRanges >= 3,
                  let pathRange = Range(match.range(at: 1), in: expandedAssetsHTML),
                  let verRange = Range(match.range(at: 2), in: expandedAssetsHTML) else {
                continue
            }
            let relPath = String(expandedAssetsHTML[pathRange])
            let verPart = String(expandedAssetsHTML[verRange])
            var tuple = verPart.split(separator: ".").compactMap { Int($0) }
            while tuple.count < 3 { tuple.append(0) }

            var revSuffix = ""
            if match.numberOfRanges >= 4,
               let revRange = Range(match.range(at: 3), in: expandedAssetsHTML) {
                let revStr = String(expandedAssetsHTML[revRange])
                tuple.append(Int(revStr) ?? 0)
                revSuffix = "_\(revStr)"
            } else {
                tuple.append(0)
            }

            guard let url = URL(string: "https://github.com" + relPath) else { continue }
            let release = ResolvedReleaseInfo(
                version: "CX\(verPart)\(revSuffix)",
                asset: ReleaseAsset(name: url.lastPathComponent, downloadURL: url)
            )
            if let current = best {
                if current.tuple.lexicographicallyPrecedes(tuple) {
                    best = (tuple, release)
                }
            } else {
                best = (tuple, release)
            }
        }
        return best?.release
    }

    public static func parseRenpySDKAsset(latestHTML: String) -> ReleaseAsset? {
        guard let regex = renpySDKRegex,
              let match = regex.firstMatch(in: latestHTML, range: NSRange(latestHTML.startIndex..., in: latestHTML)),
              let range = Range(match.range, in: latestHTML) else {
            return nil
        }
        let urlStr = String(latestHTML[range])
        guard let url = URL(string: urlStr) else { return nil }
        return ReleaseAsset(name: url.lastPathComponent, downloadURL: url)
    }

    private static func fetchEasyRPGVersionTag() async throws -> String? {
        let html = try await fetchText("https://easyrpg.org/player/downloads/")
        return regexCaptureGroups(in: html, regex: easyRPGVersionRegex).first
    }

    private static func extractMkxpVersion(from name: String) -> String? {
        regexCaptureGroups(in: name, regex: mkxpVersionRegex).first
    }

    private static func extractRenpyVersion(from name: String) -> String? {
        regexCaptureGroups(in: name, regex: renpyVersionRegex).first
    }

    private static func fetchGitHubWebRelease(
        repo: String,
        backend: RuntimeBackend,
        preferARM64: Bool
    ) async throws -> ResolvedReleaseInfo {
        let releasesHTML = try await fetchText("https://github.com/\(repo)/releases")
        let expandedURLs = regexCaptureGroups(
            in: releasesHTML,
            regex: githubExpandedAssetsRegex
        )
        for expandedURL in expandedURLs.prefix(3) {
            let fragHTML = try await fetchText(expandedURL)
            let relPaths = regexCaptureGroups(
                in: fragHTML,
                regex: githubDownloadLinkRegex
            )
            let assets = relPaths.compactMap { rel -> ReleaseAsset? in
                guard let url = URL(string: "https://github.com" + rel) else { return nil }
                return ReleaseAsset(name: url.lastPathComponent, downloadURL: url)
            }
            if let chosen = selectBestAsset(from: assets, backend: backend, preferARM64: preferARM64) {
                let tag = URL(string: expandedURL)?.lastPathComponent ?? "latest"
                return ResolvedReleaseInfo(version: tag, asset: chosen)
            }
        }
        throw RuntimeInstallError.noMatchingMacOSAsset(backend)
    }

    private static func fetchData(_ urlString: String) async throws -> Data {
        guard let url = URL(string: urlString) else {
            throw RuntimeInstallError.downloadFailed("Invalid URL: \(urlString)")
        }
        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0 Playfolio/0.9", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 20

        for attempt in 0..<2 {
            try Task.checkCancellation()
            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                    let retryableHTTP = http.statusCode == 429 || (500...599).contains(http.statusCode)
                    if attempt == 0 && retryableHTTP {
                        try await Task.sleep(for: .milliseconds(700))
                        continue
                    }
                    throw RuntimeInstallError.downloadFailed("HTTP \(http.statusCode) from \(url.host ?? urlString)")
                }
                return data
            } catch {
                if error is CancellationError || Task.isCancelled {
                    throw error
                }
                let retryableURLError: Bool = {
                    guard let urlError = error as? URLError else { return false }
                    switch urlError.code {
                    case .timedOut, .networkConnectionLost, .cannotConnectToHost, .notConnectedToInternet:
                        return true
                    default:
                        return false
                    }
                }()
                if attempt == 0 && retryableURLError {
                    try await Task.sleep(for: .milliseconds(700))
                    continue
                }
                throw error
            }
        }
        throw RuntimeInstallError.downloadFailed("Request failed for \(url.host ?? urlString)")
    }

    internal static func fetchText(_ urlString: String) async throws -> String {
        let data = try await fetchData(urlString)
        return String(decoding: data, as: UTF8.self)
    }

    internal static func regexCaptureGroups(in text: String, pattern: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        return regexCaptureGroups(in: text, regex: regex)
    }

    private static func regexCaptureGroups(in text: String, regex: NSRegularExpression?) -> [String] {
        guard let regex else { return [] }
        let matches = regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
        return matches.compactMap { match -> String? in
            guard match.numberOfRanges >= 2, let r = Range(match.range(at: 1), in: text) else { return nil }
            return String(text[r])
        }
    }
}

// MARK: - High-Speed Native URLSessionDownloadDelegate Wrapper

internal final class FastFileDownloader: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<URL, Error>?
    private var task: URLSessionDownloadTask?
    private var session: URLSession?
    private var destinationURL: URL?
    private var onProgress: (@Sendable (Double, String) -> Void)?
    private var startedAt = CFAbsoluteTimeGetCurrent()
    private var lastReportAt: CFAbsoluteTime = 0

    func download(
        from url: URL,
        fileName: String,
        onProgress: @escaping @Sendable (Double, String) -> Void
    ) async throws -> URL {
        let tempDest = FileManager.default.temporaryDirectory
            .appendingPathComponent("haku-dl-\(UUID().uuidString)-\(fileName)")

        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0 Playfolio/0.9", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 300

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { cont in
                lock.withLock {
                    self.continuation = cont
                    self.destinationURL = tempDest
                    self.onProgress = onProgress
                    self.startedAt = CFAbsoluteTimeGetCurrent()
                    self.lastReportAt = 0

                    let cfg = URLSessionConfiguration.default
                    cfg.waitsForConnectivity = true
                    cfg.httpMaximumConnectionsPerHost = 4
                    let sess = URLSession(configuration: cfg, delegate: self, delegateQueue: nil)
                    self.session = sess
                    let dlTask = sess.downloadTask(with: request)
                    self.task = dlTask
                    dlTask.resume()
                }
            }
        } onCancel: {
            let taskToCancel = lock.withLock { self.task }
            taskToCancel?.cancel()
        }
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        let now = CFAbsoluteTimeGetCurrent()
        let callback: (@Sendable (Double, String) -> Void)? = lock.withLock {
            guard now - lastReportAt >= 0.12 else { return nil }
            lastReportAt = now
            return onProgress
        }
        guard let callback else { return }

        let elapsed = max(0.05, now - startedAt)
        let speedMBs = Double(totalBytesWritten) / 1_048_576.0 / elapsed
        let mbDone = String(format: "%.1f", Double(totalBytesWritten) / 1_048_576.0)

        if totalBytesExpectedToWrite > 0 {
            let ratio = min(1.0, Double(totalBytesWritten) / Double(totalBytesExpectedToWrite))
            let mbTotal = String(format: "%.1f", Double(totalBytesExpectedToWrite) / 1_048_576.0)
            let speedStr = String(format: "%.1f MB/s", speedMBs)
            callback(ratio, "\(mbDone) / \(mbTotal) MB · \(speedStr)")
        } else {
            let speedStr = String(format: "%.1f MB/s", speedMBs)
            callback(0.5, "\(mbDone) MB · \(speedStr)")
        }
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        if let http = downloadTask.response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            finish(with: .failure(RuntimeInstallError.downloadFailed("HTTP \(http.statusCode)")))
            return
        }

        let dest = lock.withLock { destinationURL }
        guard let dest else {
            finish(with: .failure(RuntimeInstallError.downloadFailed("Missing temporary destination")))
            return
        }

        do {
            let fm = FileManager.default
            if fm.fileExists(atPath: dest.path) {
                try fm.removeItem(at: dest)
            }
            try fm.moveItem(at: location, to: dest)
            finish(with: .success(dest))
        } catch {
            finish(with: .failure(error))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error {
            finish(with: .failure(error))
        }
    }

    private func finish(with result: Result<URL, Error>) {
        let (cont, sess) = lock.withLock { () -> (CheckedContinuation<URL, Error>?, URLSession?) in
            let c = self.continuation
            self.continuation = nil
            let s = self.session
            self.session = nil
            self.task = nil
            return (c, s)
        }
        sess?.finishTasksAndInvalidate()
        cont?.resume(with: result)
    }
}

// MARK: - RuntimeInstallManager

@MainActor
@Observable
public final class RuntimeInstallManager {
    public private(set) var states: [RuntimeBackend: RuntimeInstallState] = [:]
    private var activeTasks: [RuntimeBackend: Task<Void, Never>] = [:]

    private let registry: RuntimeRegistry
    private let hardware: HardwareProfile

    public init(registry: RuntimeRegistry = RuntimeRegistry(), hardware: HardwareProfile = .current()) {
        self.registry = registry
        self.hardware = hardware
    }

    public func state(for backend: RuntimeBackend) -> RuntimeInstallState {
        states[backend] ?? .idle
    }

    public func cancelInstall(for backend: RuntimeBackend) {
        activeTasks[backend]?.cancel()
        activeTasks.removeValue(forKey: backend)
        states[backend] = .idle
    }

    public func install(
        backend: RuntimeBackend,
        onCompleted: @escaping @MainActor () async -> Void
    ) {
        guard activeTasks[backend] == nil else { return }
        guard RuntimeInstallCatalog.canAutoInstall(backend) else {
            states[backend] = .failed(RuntimeInstallError.unsupportedBackend(backend).localizedDescription)
            return
        }

        let preferARM64 = hardware.isAppleSilicon
        let archName = hardware.architecture
        let runtimesRoot = registry.runtimesRootURL
        let reg = registry
        let descriptor = reg.descriptor(for: backend)
        let storage = RuntimeStorageManager(runtimesRootURL: runtimesRoot)

        states[backend] = .fetchingMetadata

        let task = Task { [weak self] in
            guard let self else { return }
            defer {
                self.activeTasks.removeValue(forKey: backend)
            }

            let startedAt = CFAbsoluteTimeGetCurrent()
            do {
                storage.appendInstallLog("[\(backend.rawValue)] Resolving latest release (preferARM64=\(preferARM64))...")
                let release = try await RuntimeInstallCatalog.resolveLatestRelease(for: backend, preferARM64: preferARM64)
                let asset = release.asset
                storage.appendInstallLog("[\(backend.rawValue)] Resolved version=\(release.version) asset=\(asset.name) url=\(asset.downloadURL.absoluteString)")
                try Task.checkCancellation()

                self.states[backend] = .downloading(progress: 0, detail: asset.name)
                let downloader = FastFileDownloader()
                let tempArchiveURL = try await downloader.download(from: asset.downloadURL, fileName: asset.name) { [weak self] progress, detail in
                    Task { @MainActor [weak self] in
                        guard let self, self.activeTasks[backend] != nil else { return }
                        self.states[backend] = .downloading(progress: progress, detail: detail)
                    }
                }
                defer { try? FileManager.default.removeItem(at: tempArchiveURL) }

                try Task.checkCancellation()
                self.states[backend] = .extracting

                let stagingDir = runtimesRoot.appendingPathComponent(".staging-\(backend.rawValue)-\(UUID().uuidString)", isDirectory: true)
                let finalDir = storage.managedDirectory(for: backend)
                let preferredBinaryName = descriptor.executableNames.first ?? backend.rawValue

                let verifiedExe: URL = try await Task.detached(priority: .userInitiated) {
                    let fm = FileManager.default
                    defer {
                        if fm.fileExists(atPath: stagingDir.path) {
                            try? fm.removeItem(at: stagingDir)
                        }
                    }

                    try Self.extractRuntimeArchive(
                        tempArchiveURL,
                        to: stagingDir,
                        preferredBinaryName: preferredBinaryName
                    )
                    storage.repairExecutablePermissions(in: stagingDir)
                    _ = try? Self.runTool("/usr/bin/xattr", args: ["-dr", "com.apple.quarantine", stagingDir.path])

                    guard let stagedExe = reg.resolveExecutable(insideDirectory: stagingDir, backend: backend) else {
                        let contents = (try? fm.subpathsOfDirectory(atPath: stagingDir.path).prefix(20).joined(separator: ", ")) ?? ""
                        storage.appendInstallLog("[\(backend.rawValue)] ERROR: no runnable executable found in staging. Sample paths: \(contents)")
                        throw RuntimeInstallError.executableNotFoundAfterInstall(backend)
                    }

                    // Smoke-test Wine dynamic library dependencies in staging before committing to Runtimes/
                    if backend == .microWine {
                        let binDir = stagedExe.deletingLastPathComponent()
                        let libDir = binDir.deletingLastPathComponent().appendingPathComponent("lib", isDirectory: true)
                        let wineserver = binDir.appendingPathComponent("wineserver")
                        let smokeBin = fm.isExecutableFile(atPath: wineserver.path) ? wineserver : stagedExe
                        let smokeOut = try Self.runTool(
                            smokeBin.path,
                            args: ["--version"],
                            env: ["DYLD_FALLBACK_LIBRARY_PATH": "\(libDir.path):/usr/lib"]
                        )
                        if smokeOut.localizedCaseInsensitiveContains("Library not loaded") {
                            storage.appendInstallLog("[\(backend.rawValue)] ERROR: Wine dylib smoke test failed: \(smokeOut)")
                            throw RuntimeInstallError.extractionFailed("Wine runtime missing macOS dynamic libraries: \(smokeOut.prefix(240))")
                        }
                    }

                    let installedSize = storage.directorySizeBytes(at: stagingDir)
                    let manifest = RuntimeManifest(
                        backend: backend,
                        version: release.version,
                        assetName: asset.name,
                        downloadURL: asset.downloadURL.absoluteString,
                        architecture: archName,
                        diskSizeBytes: installedSize
                    )
                    try storage.writeManifest(manifest, into: stagingDir)

                    try fm.createDirectory(at: runtimesRoot, withIntermediateDirectories: true)
                    if fm.fileExists(atPath: finalDir.path) {
                        try fm.removeItem(at: finalDir)
                    }
                    try fm.moveItem(at: stagingDir, to: finalDir)

                    guard let finalExe = reg.resolve(backend).executableURL else {
                        throw RuntimeInstallError.executableNotFoundAfterInstall(backend)
                    }
                    return finalExe
                }.value

                let elapsed = String(format: "%.1fs", CFAbsoluteTimeGetCurrent() - startedAt)
                storage.appendInstallLog("[\(backend.rawValue)] SUCCESS in \(elapsed) -> \(verifiedExe.path)")
                self.states[backend] = .installed(verifiedExe)
                await onCompleted()
            } catch {
                if Self.isCancellationError(error) || Task.isCancelled {
                    storage.appendInstallLog("[\(backend.rawValue)] Cancelled by user.")
                    self.states[backend] = .idle
                } else {
                    storage.appendInstallLog("[\(backend.rawValue)] FAILED: \(error.localizedDescription)")
                    self.states[backend] = .failed(error.localizedDescription)
                }
            }
        }

        activeTasks[backend] = task
    }

    private static func isCancellationError(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        if let urlError = error as? URLError, urlError.code == .cancelled { return true }
        let nsError = error as NSError
        return nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled
    }

    // MARK: - Native macOS Archive Extraction

    nonisolated private static func extractRuntimeArchive(
        _ archiveURL: URL,
        to destinationURL: URL,
        preferredBinaryName: String
    ) throws {
        let fm = FileManager.default
        if fm.fileExists(atPath: destinationURL.path) {
            try fm.removeItem(at: destinationURL)
        }
        try fm.createDirectory(at: destinationURL, withIntermediateDirectories: true)

        let lower = archiveURL.lastPathComponent.lowercased()
        if lower.hasSuffix(".zip") {
            // Native ditto preserves UNIX +x permissions, symlinks (.framework), and Apple resource metadata
            try runTool("/usr/bin/ditto", args: ["-xk", archiveURL.path, destinationURL.path])

            // Unpack nested zip wrapper if present (e.g., nightly.link wraps .app.zip inside an outer zip)
            if let items = try? fm.contentsOfDirectory(at: destinationURL, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
                let innerZips = items.filter { $0.pathExtension.lowercased() == "zip" }
                if innerZips.count == items.count && !innerZips.isEmpty {
                    for innerZip in innerZips {
                        try runTool("/usr/bin/ditto", args: ["-xk", innerZip.path, destinationURL.path])
                        try? fm.removeItem(at: innerZip)
                    }
                }
            }
        } else if lower.hasSuffix(".tar.gz") || lower.hasSuffix(".tgz") || lower.hasSuffix(".tar.xz") {
            try runTool("/usr/bin/tar", args: ["-xf", archiveURL.path, "-C", destinationURL.path])
        } else if lower.hasSuffix(".dmg") {
            try extractDMG(archiveURL, to: destinationURL)
        } else if lower.hasSuffix("_darwin") || lower.hasSuffix("-darwin") {
            let targetBinary = destinationURL.appendingPathComponent(preferredBinaryName)
            try fm.copyItem(at: archiveURL, to: targetBinary)
            try runTool("/bin/chmod", args: ["+x", targetBinary.path])
        } else {
            throw RuntimeInstallError.extractionFailed("Unsupported archive format: \(archiveURL.lastPathComponent)")
        }
    }

    nonisolated private static func extractDMG(_ dmgURL: URL, to destinationURL: URL) throws {
        let mountDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("haku-dmg-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: mountDir, withIntermediateDirectories: true)
        defer {
            _ = try? runTool("/usr/bin/hdiutil", args: ["detach", mountDir.path, "-force"])
            try? FileManager.default.removeItem(at: mountDir)
        }

        try runTool("/usr/bin/hdiutil", args: ["attach", dmgURL.path, "-nobrowse", "-readonly", "-mountpoint", mountDir.path])

        let fm = FileManager.default
        let items = try fm.contentsOfDirectory(at: mountDir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
        var copiedAny = false
        for item in items where item.lastPathComponent != "Applications" {
            let target = destinationURL.appendingPathComponent(item.lastPathComponent)
            try runTool("/usr/bin/ditto", args: [item.path, target.path])
            copiedAny = true
        }
        if !copiedAny {
            throw RuntimeInstallError.extractionFailed("Mounted DMG contained no installable files.")
        }
    }

    @discardableResult
    nonisolated private static func runTool(_ executable: String, args: [String], env: [String: String]? = nil) throws -> String {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: executable)
        proc.arguments = args
        if let env {
            var merged = ProcessInfo.processInfo.environment
            for (k, v) in env { merged[k] = v }
            proc.environment = merged
        }
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = pipe
        try proc.run()
        proc.waitUntilExit()
        let out = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        if proc.terminationStatus != 0 {
            throw RuntimeInstallError.extractionFailed("\(executable) exited \(proc.terminationStatus): \(out)")
        }
        return out
    }
}
