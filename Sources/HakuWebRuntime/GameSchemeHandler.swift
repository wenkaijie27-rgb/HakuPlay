import Foundation
import HakuCore
import WebKit

private final class StoppedTaskTracker: @unchecked Sendable {
    private let lock = NSLock()
    private var stopped: Set<ObjectIdentifier> = []

    func insert(_ id: ObjectIdentifier) {
        lock.withLock { _ = stopped.insert(id) }
    }

    func remove(_ id: ObjectIdentifier) {
        lock.withLock { _ = stopped.remove(id) }
    }

    func contains(_ id: ObjectIdentifier) -> Bool {
        lock.withLock { stopped.contains(id) }
    }
}

/// Caches normalized (lowercased NFC) directory entries so Windows-authored games with
/// mismatched casing or macOS NFD filenames resolve reliably without repeated full scans.
private final class CaseInsensitivePathCache: @unchecked Sendable {
    private let lock = NSLock()
    private var entriesByDir: [String: [String: String]] = [:]

    func resolve(base: URL, relative: String, fm: FileManager) -> URL? {
        let components = relative.split(separator: "/").map(String.init)
        guard !components.isEmpty else { return base }
        var current = base
        for part in components {
            if part == "." || part.isEmpty { continue }
            if part == ".." {
                let parent = current.deletingLastPathComponent().standardizedFileURL
                let basePath = base.standardizedFileURL.path
                guard parent.path == basePath || parent.path.hasPrefix(basePath + "/") else { return nil }
                current = parent
                continue
            }
            let exact = current.appendingPathComponent(part)
            if fm.fileExists(atPath: exact.path) {
                current = exact
                continue
            }
            guard let matchedName = lookupEntry(in: current, matching: part, fm: fm) else {
                return nil
            }
            current = current.appendingPathComponent(matchedName)
        }
        let std = current.standardizedFileURL
        let basePath = base.standardizedFileURL.path
        return (std.path == basePath || std.path.hasPrefix(basePath + "/")) ? std : nil
    }

    func invalidate(directory: URL) {
        let key = directory.standardizedFileURL.path
        lock.withLock {
            _ = entriesByDir.removeValue(forKey: key)
        }
    }

    private func lookupEntry(in dir: URL, matching name: String, fm: FileManager) -> String? {
        let key = dir.standardizedFileURL.path
        let target = name.precomposedStringWithCanonicalMapping.lowercased()
        let map: [String: String] = lock.withLock {
            if let cached = entriesByDir[key] { return cached }
            var built: [String: String] = [:]
            if let items = try? fm.contentsOfDirectory(atPath: key) {
                for item in items {
                    built[item.precomposedStringWithCanonicalMapping.lowercased()] = item
                }
            }
            if entriesByDir.count > 256 {
                entriesByDir.removeAll(keepingCapacity: true)
            }
            entriesByDir[key] = built
            return built
        }
        return map[target]
    }
}

/// Serves local game assets over `haku-game://` and handles synchronous Node `fs` & MTool translation RPC calls.
public final class GameSchemeHandler: NSObject, WKURLSchemeHandler {
    public static let scheme = "haku-game"

    /// Valid 1×1 transparent PNG used by the Missing-Image Asset Guard so stale preloader
    /// references (e.g. `img/menu/SumRndmDde.png`) never crash RPG Maker MV/MZ games on boot.
    private nonisolated static let transparentPNG1x1 = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=")!
    private nonisolated static let guardImageExtensions: Set<String> = ["png", "jpg", "jpeg", "webp", "gif"]
    private nonisolated static let audioFallbackExtensions: [String] = ["ogg", "m4a", "mp3", "wav", "opus"]

    private let gameRootURL: URL
    private let webBaseURL: URL
    private let saveDirectoryURL: URL
    private let mtoolDictionary: MToolDictionary?
    private let enableMissingImageGuard: Bool
    private let enableAudioSiblingFallback: Bool
    private let shimScriptSource: String?
    private let onDiagnosticLog: (@Sendable (String) -> Void)?
    private let pathCache = CaseInsensitivePathCache()

    private nonisolated static let headOpenRegex = try? NSRegularExpression(pattern: #"<head(?:\s[^>]*)?>"#, options: [.caseInsensitive])
    private nonisolated static let blockedHostSystemPrefixes: [String] = [
        "/etc", "/users", "/system", "/library", "/var", "/private",
        "/tmp", "/bin", "/sbin", "/usr", "/opt", "/volumes", "/applications", "/dev"
    ]

    private let lock = NSLock()
    private let ioQueue = DispatchQueue(label: "com.hakuplay.scheme.io", qos: .userInitiated, attributes: .concurrent)
    private var activeTasks: [ObjectIdentifier: any WKURLSchemeTask] = [:]
    private let stoppedTracker = StoppedTaskTracker()
    private var syncTranslationTable: [String: String] = [:]

    public init(
        gameRootURL: URL,
        entryRelativePath: String?,
        saveDirectoryURL: URL,
        mtoolDictionary: MToolDictionary?,
        enableMissingImageGuard: Bool = true,
        enableAudioSiblingFallback: Bool = true,
        shimScriptSource: String? = nil,
        onDiagnosticLog: (@Sendable (String) -> Void)? = nil
    ) {
        self.gameRootURL = gameRootURL.standardizedFileURL
        if let entryRelativePath, entryRelativePath.contains("/") {
            let relDir = (entryRelativePath as NSString).deletingLastPathComponent
            self.webBaseURL = gameRootURL.appendingPathComponent(relDir, isDirectory: true).standardizedFileURL
        } else {
            self.webBaseURL = gameRootURL.standardizedFileURL
        }
        self.saveDirectoryURL = saveDirectoryURL.standardizedFileURL
        self.mtoolDictionary = mtoolDictionary
        self.enableMissingImageGuard = enableMissingImageGuard
        self.enableAudioSiblingFallback = enableAudioSiblingFallback
        self.shimScriptSource = shimScriptSource
        self.onDiagnosticLog = onDiagnosticLog
        super.init()
    }

    public func refreshSyncTranslationCache() async {
        guard let mtoolDictionary else { return }
        let entries = await mtoolDictionary.allEntries()
        lock.withLock {
            self.syncTranslationTable = entries
        }
    }

    public func webView(_ webView: WKWebView, start urlSchemeTask: any WKURLSchemeTask) {
        let taskID = ObjectIdentifier(urlSchemeTask)
        stoppedTracker.remove(taskID)

        guard let url = urlSchemeTask.request.url else {
            fail(task: urlSchemeTask, id: taskID, code: 400, message: "Missing URL")
            return
        }

        let host = url.host?.lowercased() ?? ""
        let path = url.path

        if path == "/__haku_shim__.js", let shimScriptSource {
            let data = Data(shimScriptSource.utf8)
            respond(task: urlSchemeTask, id: taskID, statusCode: 200, mimeType: "application/javascript; charset=utf-8", data: data, url: url)
            return
        }
        if host == "__haku_fs__" || path.hasPrefix("/__haku_fs__/") {
            handleFileSystemRPC(url: url, task: urlSchemeTask, id: taskID)
            return
        }
        if host == "__haku_translate__" || path.hasPrefix("/__haku_translate__/") {
            handleTranslateRPC(task: urlSchemeTask, id: taskID)
            return
        }

        serveStaticAsset(url: url, task: urlSchemeTask, id: taskID)
    }

    public func webView(_ webView: WKWebView, stop urlSchemeTask: any WKURLSchemeTask) {
        let taskID = ObjectIdentifier(urlSchemeTask)
        activeTasks.removeValue(forKey: taskID)
        stoppedTracker.insert(taskID)
    }

    nonisolated private func isStopped(_ id: ObjectIdentifier) -> Bool {
        stoppedTracker.contains(id)
    }

    nonisolated private func clearStopped(_ id: ObjectIdentifier) {
        stoppedTracker.remove(id)
    }

    // MARK: - Static Asset Serving

    private struct StaticAssetPayload: Sendable {
        let statusCode: Int
        let headers: [String: String]
        let data: Data
    }

    private func serveStaticAsset(url: URL, task: any WKURLSchemeTask, id: ObjectIdentifier) {
        var relPath = url.path.replacingOccurrences(of: "\\", with: "/")
        if relPath.hasPrefix("/") {
            relPath.removeFirst()
        }
        if relPath.isEmpty {
            relPath = "index.html"
        }

        activeTasks[id] = task
        let targetRelPath = relPath
        let rangeHeader = task.request.value(forHTTPHeaderField: "Range")
        let gameRoot = gameRootURL
        let webBase = webBaseURL
        let cache = pathCache
        let guardEnabled = enableMissingImageGuard
        let audioFallbackEnabled = enableAudioSiblingFallback
        let injectShim = (shimScriptSource != nil)
        let logCallback = onDiagnosticLog

        ioQueue.async { [weak self] in
            guard let self else { return }
            if self.isStopped(id) {
                DispatchQueue.main.async {
                    self.activeTasks.removeValue(forKey: id)
                    self.clearStopped(id)
                }
                return
            }

            let payload = Self.loadStaticAssetPayload(
                relPath: targetRelPath,
                rangeHeader: rangeHeader,
                gameRoot: gameRoot,
                webBase: webBase,
                pathCache: cache,
                enableMissingImageGuard: guardEnabled,
                enableAudioSiblingFallback: audioFallbackEnabled,
                injectSameOriginShim: injectShim,
                onDiagnosticLog: logCallback
            )

            DispatchQueue.main.async {
                self.finishStaticAsset(id: id, url: url, payload: payload)
            }
        }
    }

    private func finishStaticAsset(id: ObjectIdentifier, url: URL, payload: StaticAssetPayload) {
        guard let task = activeTasks.removeValue(forKey: id) else {
            clearStopped(id)
            return
        }
        respondHTTP(task: task, id: id, url: url, statusCode: payload.statusCode, headers: payload.headers, data: payload.data)
    }

    nonisolated private static func resolveStaticFile(
        relPath: String,
        gameRoot: URL,
        webBase: URL,
        pathCache: CaseInsensitivePathCache,
        fm: FileManager
    ) -> URL? {
        if let c = safeJoin(base: gameRoot, relative: relPath), fm.fileExists(atPath: c.path), !isDirectory(c, fm: fm) {
            return c
        }
        if let w = safeJoin(base: webBase, relative: relPath), fm.fileExists(atPath: w.path), !isDirectory(w, fm: fm) {
            return w
        }
        if let c = pathCache.resolve(base: gameRoot, relative: relPath, fm: fm), !isDirectory(c, fm: fm) {
            return c
        }
        if webBase != gameRoot,
           let w = pathCache.resolve(base: webBase, relative: relPath, fm: fm), !isDirectory(w, fm: fm) {
            return w
        }
        return nil
    }

    nonisolated private static func loadStaticAssetPayload(
        relPath: String,
        rangeHeader: String?,
        gameRoot: URL,
        webBase: URL,
        pathCache: CaseInsensitivePathCache,
        enableMissingImageGuard: Bool,
        enableAudioSiblingFallback: Bool,
        injectSameOriginShim: Bool,
        onDiagnosticLog: (@Sendable (String) -> Void)?
    ) -> StaticAssetPayload {
        let normalizedRel = relPath.replacingOccurrences(of: "\\", with: "/")
        let fm = FileManager.default

        var fileURL: URL? = resolveStaticFile(
            relPath: normalizedRel,
            gameRoot: gameRoot,
            webBase: webBase,
            pathCache: pathCache,
            fm: fm
        )
        if fileURL == nil, normalizedRel.contains("%"),
           let decoded = normalizedRel.removingPercentEncoding,
           decoded != normalizedRel {
            fileURL = resolveStaticFile(
                relPath: decoded,
                gameRoot: gameRoot,
                webBase: webBase,
                pathCache: pathCache,
                fm: fm
            )
        }

        if fileURL == nil {
            let lowerRel = normalizedRel.lowercased()
            let ext = (normalizedRel as NSString).pathExtension.lowercased()
            if enableAudioSiblingFallback && audioFallbackExtensions.contains(ext) {
                let stem = (normalizedRel as NSString).deletingPathExtension
                for altExt in audioFallbackExtensions where altExt != ext {
                    let altRel = "\(stem).\(altExt)"
                    var sibling = resolveStaticFile(
                        relPath: altRel,
                        gameRoot: gameRoot,
                        webBase: webBase,
                        pathCache: pathCache,
                        fm: fm
                    )
                    if sibling == nil, altRel.contains("%"),
                       let decodedAlt = altRel.removingPercentEncoding,
                       decodedAlt != altRel {
                        sibling = resolveStaticFile(
                            relPath: decodedAlt,
                            gameRoot: gameRoot,
                            webBase: webBase,
                            pathCache: pathCache,
                            fm: fm
                        )
                    }
                    if let sibling {
                        fileURL = sibling
                        onDiagnosticLog?("[Asset Fallback] '\(normalizedRel)' → served sibling '\(sibling.lastPathComponent)'\n")
                        break
                    }
                }
            }

            if fileURL == nil {
                let isImageUnderImgDir = (lowerRel.hasPrefix("img/") || lowerRel.hasPrefix("www/img/"))
                    && guardImageExtensions.contains(ext)
                if enableMissingImageGuard && isImageUnderImgDir {
                    onDiagnosticLog?("[Asset Guard] Missing image '\(normalizedRel)' — substituted 1×1 transparent PNG so the game can continue.\n")
                    return StaticAssetPayload(
                        statusCode: 200,
                        headers: [
                            "Content-Type": "image/png",
                            "Content-Length": "\(transparentPNG1x1.count)",
                            "Access-Control-Allow-Origin": "*",
                            "X-Playfolio-Fallback": "missing-image"
                        ],
                        data: transparentPNG1x1
                    )
                }

                onDiagnosticLog?("[Asset 404] '\(normalizedRel)'\n")
            }
        }

        let notFound = StaticAssetPayload(
            statusCode: 404,
            headers: [
                "Content-Type": "text/plain; charset=utf-8",
                "Content-Length": "9",
                "Access-Control-Allow-Origin": "*"
            ],
            data: Data("Not Found".utf8)
        )

        guard let fileURL else { return notFound }
        let mime = mimeType(for: fileURL.pathExtension.lowercased())

        // Zero-copy slice read for Range requests (audio/video seeking) without loading full media into RAM
        if let rangeHeader,
           let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey]),
           let totalSize = values.fileSize,
           totalSize > 0,
           let slice = parseByteRange(rangeHeader, totalLength: totalSize),
           let handle = try? FileHandle(forReadingFrom: fileURL) {
            defer { try? handle.close() }
            do {
                try handle.seek(toOffset: UInt64(slice.lowerBound))
                let subdata = try handle.read(upToCount: slice.count) ?? Data()
                let headers: [String: String] = [
                    "Content-Type": mime,
                    "Content-Length": "\(subdata.count)",
                    "Content-Range": "bytes \(slice.lowerBound)-\(slice.lowerBound + max(0, subdata.count - 1))/\(totalSize)",
                    "Accept-Ranges": "bytes",
                    "Access-Control-Allow-Origin": "*"
                ]
                return StaticAssetPayload(statusCode: 206, headers: headers, data: subdata)
            } catch {
                // Fall through to full read on seek/read edge case
            }
        }

        guard let rawData = try? Data(contentsOf: fileURL, options: [.mappedIfSafe]) else {
            return notFound
        }

        let ext = fileURL.pathExtension.lowercased()
        let data: Data
        if injectSameOriginShim && (ext == "html" || ext == "htm") {
            let tag = "<script src=\"haku-game://game/__haku_shim__.js\"></script>"
            let html = String(decoding: rawData, as: UTF8.self)
            let injected: String
            if html.contains("/__haku_shim__.js") {
                injected = html
            } else if let regex = headOpenRegex,
                      let match = regex.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
                      let range = Range(match.range, in: html) {
                var copy = html
                copy.insert(contentsOf: "\n" + tag, at: range.upperBound)
                injected = copy
            } else {
                injected = tag + "\n" + html
            }
            data = Data(injected.utf8)
        } else {
            data = rawData
        }

        let headers: [String: String] = [
            "Content-Type": mime,
            "Content-Length": "\(data.count)",
            "Accept-Ranges": "bytes",
            "Access-Control-Allow-Origin": "*"
        ]
        return StaticAssetPayload(statusCode: 200, headers: headers, data: data)
    }

    // MARK: - Synchronous Node fs RPC

    private func handleFileSystemRPC(url: URL, task: any WKURLSchemeTask, id: ObjectIdentifier) {
        let op = url.lastPathComponent
        let bodyData = task.request.httpBody ?? Data()
        let json = (try? JSONSerialization.jsonObject(with: bodyData) as? [String: Any]) ?? [:]
        let rawPath = (json["path"] as? String) ?? ""

        let fm = FileManager.default
        var resultPayload: [String: Any] = ["ok": false]

        if let targetURL = resolveVirtualPath(rawPath) {
            switch op {
            case "existsSync":
                let exists = fm.fileExists(atPath: targetURL.path)
                resultPayload = ["ok": true, "exists": exists]

            case "statSync":
                var isDir: ObjCBool = false
                if fm.fileExists(atPath: targetURL.path, isDirectory: &isDir) {
                    let attrs = (try? fm.attributesOfItem(atPath: targetURL.path)) ?? [:]
                    let size = (attrs[.size] as? NSNumber)?.intValue ?? 0
                    let mtimeMs = ((attrs[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0) * 1000.0
                    resultPayload = ["ok": true, "isDirectory": isDir.boolValue, "size": size, "mtimeMs": mtimeMs]
                } else {
                    resultPayload = ["ok": false, "error": "ENOENT"]
                }

            case "mkdirSync":
                do {
                    try fm.createDirectory(at: targetURL, withIntermediateDirectories: true)
                    pathCache.invalidate(directory: targetURL.deletingLastPathComponent())
                    pathCache.invalidate(directory: targetURL)
                    resultPayload = ["ok": true]
                } catch {
                    resultPayload = ["ok": false, "error": error.localizedDescription]
                }

            case "readdirSync":
                do {
                    let items = try fm.contentsOfDirectory(atPath: targetURL.path)
                    let dirents: [[String: Any]] = items.map { item in
                        var isDir: ObjCBool = false
                        let child = targetURL.appendingPathComponent(item)
                        let exists = fm.fileExists(atPath: child.path, isDirectory: &isDir)
                        return ["name": item, "isDirectory": exists && isDir.boolValue]
                    }
                    resultPayload = ["ok": true, "entries": items, "dirents": dirents]
                } catch {
                    resultPayload = ["ok": false, "error": error.localizedDescription]
                }

            case "readFileSync":
                do {
                    let fileData = try Data(contentsOf: targetURL)
                    let encoding = (json["encoding"] as? String)?.lowercased()
                    if let encoding, encoding.contains("utf") {
                        resultPayload = ["ok": true, "text": String(decoding: fileData, as: UTF8.self)]
                    } else {
                        resultPayload = ["ok": true, "base64": fileData.base64EncodedString()]
                    }
                } catch {
                    resultPayload = ["ok": false, "error": error.localizedDescription]
                }

            case "writeFileSync":
                do {
                    try fm.createDirectory(at: targetURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                    let dataToWrite: Data
                    if let base64 = json["base64"] as? String, let decoded = Data(base64Encoded: base64) {
                        dataToWrite = decoded
                    } else if let text = json["text"] as? String {
                        dataToWrite = Data(text.utf8)
                    } else {
                        dataToWrite = Data()
                    }
                    try dataToWrite.write(to: targetURL, options: .atomic)
                    pathCache.invalidate(directory: targetURL.deletingLastPathComponent())
                    resultPayload = ["ok": true]
                } catch {
                    resultPayload = ["ok": false, "error": error.localizedDescription]
                }

            case "appendFileSync":
                do {
                    try fm.createDirectory(at: targetURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                    let dataToAppend: Data
                    if let base64 = json["base64"] as? String, let decoded = Data(base64Encoded: base64) {
                        dataToAppend = decoded
                    } else if let text = json["text"] as? String {
                        dataToAppend = Data(text.utf8)
                    } else {
                        dataToAppend = Data()
                    }
                    if fm.fileExists(atPath: targetURL.path), let handle = try? FileHandle(forWritingTo: targetURL) {
                        defer { try? handle.close() }
                        try handle.seekToEnd()
                        try handle.write(contentsOf: dataToAppend)
                    } else {
                        try dataToAppend.write(to: targetURL, options: .atomic)
                    }
                    pathCache.invalidate(directory: targetURL.deletingLastPathComponent())
                    resultPayload = ["ok": true]
                } catch {
                    resultPayload = ["ok": false, "error": error.localizedDescription]
                }

            case "renameSync":
                if let rawDest = json["dest"] as? String, let destURL = resolveVirtualPath(rawDest) {
                    do {
                        try fm.createDirectory(at: destURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                        if fm.fileExists(atPath: destURL.path) {
                            try fm.removeItem(at: destURL)
                        }
                        try fm.moveItem(at: targetURL, to: destURL)
                        pathCache.invalidate(directory: targetURL.deletingLastPathComponent())
                        pathCache.invalidate(directory: destURL.deletingLastPathComponent())
                        resultPayload = ["ok": true]
                    } catch {
                        resultPayload = ["ok": false, "error": error.localizedDescription]
                    }
                } else {
                    resultPayload = ["ok": false, "error": "Blocked unsafe dest path"]
                }

            case "copyFileSync":
                if let rawDest = json["dest"] as? String, let destURL = resolveVirtualPath(rawDest) {
                    do {
                        try fm.createDirectory(at: destURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                        if fm.fileExists(atPath: destURL.path) {
                            try fm.removeItem(at: destURL)
                        }
                        try fm.copyItem(at: targetURL, to: destURL)
                        pathCache.invalidate(directory: destURL.deletingLastPathComponent())
                        resultPayload = ["ok": true]
                    } catch {
                        resultPayload = ["ok": false, "error": error.localizedDescription]
                    }
                } else {
                    resultPayload = ["ok": false, "error": "Blocked unsafe dest path"]
                }

            case "unlinkSync", "rmdirSync", "rmSync":
                do {
                    if fm.fileExists(atPath: targetURL.path) {
                        try fm.removeItem(at: targetURL)
                    }
                    pathCache.invalidate(directory: targetURL.deletingLastPathComponent())
                    pathCache.invalidate(directory: targetURL)
                    resultPayload = ["ok": true]
                } catch {
                    resultPayload = ["ok": false, "error": error.localizedDescription]
                }

            default:
                resultPayload = ["ok": false, "error": "Unsupported fs operation: \(op)"]
            }
        } else {
            onDiagnosticLog?("[HakuFS Blocked] \(op) '\(rawPath)'\n")
            resultPayload = ["ok": false, "error": "Blocked unsafe path: \(rawPath)"]
        }

        let responseData = (try? JSONSerialization.data(withJSONObject: resultPayload)) ?? Data("{\"ok\":false}".utf8)
        respond(task: task, id: id, statusCode: 200, mimeType: "application/json", data: responseData, url: url)
    }

    // MARK: - Synchronous MTool Translation RPC

    private func handleTranslateRPC(task: any WKURLSchemeTask, id: ObjectIdentifier) {
        let bodyData = task.request.httpBody ?? Data()
        let json = (try? JSONSerialization.jsonObject(with: bodyData) as? [String: Any]) ?? [:]
        let text = (json["text"] as? String) ?? ""
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)

        let translated: String? = lock.withLock {
            if let exact = syncTranslationTable[text], !exact.isEmpty {
                return exact
            }
            if let hit = syncTranslationTable[trimmed], !hit.isEmpty {
                return hit
            }
            return nil
        }

        if translated == nil, !trimmed.isEmpty, let dict = mtoolDictionary {
            Task.detached(priority: .utility) {
                _ = await dict.lookup(trimmed)
            }
        }

        let payload: [String: Any] = [
            "ok": true,
            "hit": translated != nil,
            "translated": translated ?? text
        ]
        let responseData = (try? JSONSerialization.data(withJSONObject: payload)) ?? Data("{\"ok\":false}".utf8)
        let url = task.request.url ?? URL(string: "haku-game://__haku_translate__/lookup")!
        respond(task: task, id: id, statusCode: 200, mimeType: "application/json", data: responseData, url: url)
    }

    // MARK: - Path Sandboxing

    internal func resolveVirtualPath(_ rawPath: String) -> URL? {
        var normalized = rawPath.trimmingCharacters(in: .whitespacesAndNewlines)
        if normalized.lowercased().hasPrefix("file://") {
            normalized.removeFirst("file://".count)
        }
        if let decoded = normalized.removingPercentEncoding {
            normalized = decoded
        }
        normalized = normalized.replacingOccurrences(of: "\\", with: "/")
        while normalized.contains("//") {
            normalized = normalized.replacingOccurrences(of: "//", with: "/")
        }
        if normalized.count > 1 && normalized.hasSuffix("/") {
            normalized.removeLast()
        }

        // Check host-absolute paths inside our allowed sandbox roots first.
        if normalized.hasPrefix("/") {
            let hostCandidate = URL(fileURLWithPath: normalized).standardizedFileURL
            let savePath = saveDirectoryURL.path
            let webPath = webBaseURL.path
            let rootPath = gameRootURL.path

            if hostCandidate.path == savePath || hostCandidate.path.hasPrefix(savePath + "/") {
                return hostCandidate
            }
            for basePath in [webPath, rootPath] {
                if hostCandidate.path == basePath {
                    return URL(fileURLWithPath: basePath, isDirectory: true)
                }
                if hostCandidate.path.hasPrefix(basePath + "/") {
                    let rel = String(hostCandidate.path.dropFirst(basePath.count + 1))
                    if rel == "save" || rel.hasPrefix("save/") || rel == "www/save" || rel.hasPrefix("www/save/") {
                        let trimmedSave = rel.hasPrefix("www/") ? String(rel.dropFirst(4)) : rel
                        let saveRel = trimmedSave == "save" ? "" : String(trimmedSave.dropFirst("save/".count))
                        return Self.safeJoin(base: saveDirectoryURL, relative: saveRel)
                    }
                    return Self.safeJoin(base: URL(fileURLWithPath: basePath, isDirectory: true), relative: rel)
                }
            }

            // Strictly block real host OS directories outside the game sandbox.
            let lower = hostCandidate.path.lowercased()
            if Self.blockedHostSystemPrefixes.contains(where: { lower == $0 || lower.hasPrefix($0 + "/") }) {
                return nil
            }

            // Otherwise treat as a URL-root-relative virtual path (e.g. MV 1.5.x "/save/", "/www/data/System.json").
            normalized.removeFirst()
        }

        if normalized.hasPrefix("./") {
            normalized.removeFirst(2)
        }
        if normalized == "." || normalized.isEmpty {
            return webBaseURL
        }

        // Reject any parent traversal (`..`) that escapes the sandbox root.
        let parts = normalized.split(separator: "/").map(String.init)
        var depth = 0
        for part in parts {
            if part == ".." {
                depth -= 1
                if depth < 0 { return nil }
            } else if part != "." && !part.isEmpty {
                depth += 1
            }
        }

        // Route `save/` or `www/save/` strictly into the isolated per-game save directory.
        if normalized == "save" || normalized.hasPrefix("save/") || normalized == "www/save" || normalized.hasPrefix("www/save/") {
            let trimmedSave = normalized.hasPrefix("www/") ? String(normalized.dropFirst(4)) : normalized
            let rel = trimmedSave == "save" ? "" : String(trimmedSave.dropFirst("save/".count))
            return Self.safeJoin(base: saveDirectoryURL, relative: rel)
        }

        // Relative paths inside the game folder: handle explicit `www/` prefix when webBaseURL already ends in `www`.
        let fm = FileManager.default
        let webRelative: String
        if webBaseURL.lastPathComponent == "www" && normalized.hasPrefix("www/") {
            webRelative = String(normalized.dropFirst("www/".count))
        } else {
            webRelative = normalized
        }

        if let candidate = Self.safeJoin(base: webBaseURL, relative: webRelative), fm.fileExists(atPath: candidate.path) {
            return candidate
        }
        if let fuzzyWeb = pathCache.resolve(base: webBaseURL, relative: webRelative, fm: fm) {
            return fuzzyWeb
        }
        if let rootCandidate = Self.safeJoin(base: gameRootURL, relative: normalized), fm.fileExists(atPath: rootCandidate.path) {
            return rootCandidate
        }
        if let fuzzyRoot = pathCache.resolve(base: gameRootURL, relative: normalized, fm: fm) {
            return fuzzyRoot
        }
        if webBaseURL != gameRootURL, let candidate = Self.safeJoin(base: webBaseURL, relative: webRelative) {
            return candidate
        }
        return Self.safeJoin(base: gameRootURL, relative: normalized)
    }

    nonisolated private static func safeJoin(base: URL, relative: String) -> URL? {
        let joined = relative.isEmpty ? base : base.appendingPathComponent(relative)
        let std = joined.standardizedFileURL
        let basePath = base.standardizedFileURL.path
        if std.path == basePath || std.path.hasPrefix(basePath + "/") {
            return std
        }
        return nil
    }

    nonisolated private static func isDirectory(_ url: URL, fm: FileManager) -> Bool {
        var isDir: ObjCBool = false
        return fm.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue
    }

    nonisolated private static func parseByteRange(_ header: String, totalLength: Int) -> Range<Int>? {
        guard header.hasPrefix("bytes="), totalLength > 0 else { return nil }
        let spec = String(header.dropFirst("bytes=".count)).split(separator: ",", maxSplits: 1).first ?? ""
        let parts = spec.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 2 else { return nil }
        let start = Int(parts[0]) ?? 0
        let end = parts[1].isEmpty ? (totalLength - 1) : (Int(parts[1]) ?? (totalLength - 1))
        guard start >= 0, start <= end, end < totalLength else { return nil }
        return start..<(end + 1)
    }

    // MARK: - Task Response Helpers

    private func respond(task: any WKURLSchemeTask, id: ObjectIdentifier, statusCode: Int, mimeType: String, data: Data, url: URL) {
        let headers = [
            "Content-Type": mimeType,
            "Content-Length": "\(data.count)",
            "Access-Control-Allow-Origin": "*"
        ]
        respondHTTP(task: task, id: id, url: url, statusCode: statusCode, headers: headers, data: data)
    }

    private func respondHTTP(task: any WKURLSchemeTask, id: ObjectIdentifier, url: URL, statusCode: Int, headers: [String: String], data: Data) {
        defer { clearStopped(id) }
        guard !isStopped(id) else { return }
        if let response = HTTPURLResponse(url: url, statusCode: statusCode, httpVersion: "HTTP/1.1", headerFields: headers) {
            task.didReceive(response)
            if !isStopped(id) {
                task.didReceive(data)
            }
            if !isStopped(id) {
                task.didFinish()
            }
        }
    }

    private func fail(task: any WKURLSchemeTask, id: ObjectIdentifier, code: Int, message: String) {
        defer { clearStopped(id) }
        guard !isStopped(id) else { return }
        let err = NSError(domain: "HakuWebRuntime", code: code, userInfo: [NSLocalizedDescriptionKey: message])
        task.didFailWithError(err)
    }

    nonisolated private static func mimeType(for ext: String) -> String {
        switch ext {
        case "html", "htm": return "text/html; charset=utf-8"
        case "js", "mjs", "cjs": return "application/javascript; charset=utf-8"
        case "json": return "application/json; charset=utf-8"
        case "xml": return "application/xml; charset=utf-8"
        case "css": return "text/css; charset=utf-8"
        case "png": return "image/png"
        case "jpg", "jpeg": return "image/jpeg"
        case "webp": return "image/webp"
        case "gif": return "image/gif"
        case "svg": return "image/svg+xml"
        case "ico": return "image/x-icon"
        case "bmp": return "image/bmp"
        case "avif": return "image/avif"
        case "ogg", "opus": return "audio/ogg"
        case "m4a": return "audio/mp4"
        case "mp3": return "audio/mpeg"
        case "wav": return "audio/wav"
        case "flac": return "audio/flac"
        case "mp4", "m4v": return "video/mp4"
        case "webm": return "video/webm"
        case "ogv": return "video/ogg"
        case "woff": return "font/woff"
        case "woff2": return "font/woff2"
        case "ttf", "otf": return "font/ttf"
        case "wasm": return "application/wasm"
        case "glb": return "model/gltf-binary"
        case "gltf": return "model/gltf+json"
        case "ks", "tjs", "txt", "csv", "fnt", "atlas", "glsl", "vert", "frag": return "text/plain; charset=utf-8"
        default: return "application/octet-stream"
        }
    }
}
