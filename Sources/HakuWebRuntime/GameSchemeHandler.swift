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

/// Serves local game assets over `haku-game://` and handles synchronous Node `fs` & MTool translation RPC calls.
public final class GameSchemeHandler: NSObject, WKURLSchemeHandler {
    public static let scheme = "haku-game"

    private let gameRootURL: URL
    private let webBaseURL: URL
    private let saveDirectoryURL: URL
    private let mtoolDictionary: MToolDictionary?

    private let lock = NSLock()
    private let ioQueue = DispatchQueue(label: "com.hakuplay.scheme.io", qos: .userInitiated, attributes: .concurrent)
    private var activeTasks: [ObjectIdentifier: any WKURLSchemeTask] = [:]
    private let stoppedTracker = StoppedTaskTracker()
    private var syncTranslationTable: [String: String] = [:]

    public init(
        gameRootURL: URL,
        entryRelativePath: String?,
        saveDirectoryURL: URL,
        mtoolDictionary: MToolDictionary?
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
        if host == "__haku_fs__" {
            handleFileSystemRPC(url: url, task: urlSchemeTask, id: taskID)
            return
        }
        if host == "__haku_translate__" {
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
        var relPath = url.path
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
                webBase: webBase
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

    nonisolated private static func loadStaticAssetPayload(
        relPath: String,
        rangeHeader: String?,
        gameRoot: URL,
        webBase: URL
    ) -> StaticAssetPayload {
        let rootCandidate = safeJoin(base: gameRoot, relative: relPath)
        let webCandidate = safeJoin(base: webBase, relative: relPath)
        let fm = FileManager.default

        let fileURL: URL? = {
            if let c = rootCandidate, fm.fileExists(atPath: c.path), !isDirectory(c, fm: fm) {
                return c
            }
            if let w = webCandidate, fm.fileExists(atPath: w.path), !isDirectory(w, fm: fm) {
                return w
            }
            return nil
        }()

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

        guard let data = try? Data(contentsOf: fileURL, options: [.mappedIfSafe]) else {
            return notFound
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
                    resultPayload = ["ok": true, "isDirectory": isDir.boolValue, "size": size]
                } else {
                    resultPayload = ["ok": false, "error": "ENOENT"]
                }

            case "mkdirSync":
                do {
                    try fm.createDirectory(at: targetURL, withIntermediateDirectories: true)
                    resultPayload = ["ok": true]
                } catch {
                    resultPayload = ["ok": false, "error": error.localizedDescription]
                }

            case "readdirSync":
                do {
                    let items = try fm.contentsOfDirectory(atPath: targetURL.path)
                    resultPayload = ["ok": true, "entries": items]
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
                    resultPayload = ["ok": true]
                } catch {
                    resultPayload = ["ok": false, "error": error.localizedDescription]
                }

            case "unlinkSync":
                do {
                    if fm.fileExists(atPath: targetURL.path) {
                        try fm.removeItem(at: targetURL)
                    }
                    resultPayload = ["ok": true]
                } catch {
                    resultPayload = ["ok": false, "error": error.localizedDescription]
                }

            default:
                resultPayload = ["ok": false, "error": "Unsupported fs operation: \(op)"]
            }
        } else {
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

    private func resolveVirtualPath(_ rawPath: String) -> URL? {
        var normalized = rawPath.replacingOccurrences(of: "\\", with: "/")
        if normalized.hasPrefix("./") {
            normalized.removeFirst(2)
        }
        // Strip gameRoot or webBase prefixes if Node scripts pass path.join(process.cwd(), 'save/...')
        for prefix in [webBaseURL.path + "/", gameRootURL.path + "/"] {
            if normalized.hasPrefix(prefix) {
                normalized = String(normalized.dropFirst(prefix.count))
                break
            }
        }
        if normalized == webBaseURL.path || normalized == gameRootURL.path || normalized == "." || normalized.isEmpty {
            return webBaseURL
        }

        // Route `save/` or `save` directly into HakuPlay's isolated per-game save directory
        if normalized == "save" || normalized.hasPrefix("save/") || normalized == "www/save" || normalized.hasPrefix("www/save/") {
            let trimmedSave = normalized.hasPrefix("www/") ? String(normalized.dropFirst(4)) : normalized
            let rel = trimmedSave == "save" ? "" : String(trimmedSave.dropFirst("save/".count))
            return Self.safeJoin(base: saveDirectoryURL, relative: rel)
        }

        if normalized.hasPrefix("/") {
            // Only permit absolute paths that remain inside saveDirectoryURL, webBaseURL, or gameRootURL
            let candidate = URL(fileURLWithPath: normalized).standardizedFileURL
            for allowed in [saveDirectoryURL.path, webBaseURL.path, gameRootURL.path] {
                if candidate.path == allowed || candidate.path.hasPrefix(allowed + "/") {
                    return candidate
                }
            }
            return nil
        }

        // Relative paths inside the game folder: prefer webBaseURL if it exists or if gameRoot has www/
        if let candidate = Self.safeJoin(base: webBaseURL, relative: normalized) {
            if FileManager.default.fileExists(atPath: candidate.path) || webBaseURL != gameRootURL {
                return candidate
            }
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
        case "js", "mjs": return "application/javascript; charset=utf-8"
        case "json": return "application/json; charset=utf-8"
        case "css": return "text/css; charset=utf-8"
        case "png": return "image/png"
        case "jpg", "jpeg": return "image/jpeg"
        case "webp": return "image/webp"
        case "gif": return "image/gif"
        case "svg": return "image/svg+xml"
        case "ogg": return "audio/ogg"
        case "m4a": return "audio/mp4"
        case "mp3": return "audio/mpeg"
        case "wav": return "audio/wav"
        case "mp4": return "video/mp4"
        case "webm": return "video/webm"
        case "woff": return "font/woff"
        case "woff2": return "font/woff2"
        case "ttf", "otf": return "font/ttf"
        case "wasm": return "application/wasm"
        case "ks", "tjs", "txt", "csv": return "text/plain; charset=utf-8"
        default: return "application/octet-stream"
        }
    }
}
