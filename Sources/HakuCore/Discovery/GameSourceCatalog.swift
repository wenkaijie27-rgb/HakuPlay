import Foundation

public enum GameSourceKind: String, Codable, Sendable, CaseIterable, Identifiable {
    case rssFeed
    case jsonCatalog
    case webPortal

    public var id: String { rawValue }

    public func displayName(_ lang: AppLanguage) -> String {
        switch self {
        case .rssFeed: L10n.t("RSS 订阅源", "RSS Feed", lang)
        case .jsonCatalog: L10n.t("JSON 目录源", "JSON Catalog", lang)
        case .webPortal: L10n.t("网页直达站", "Web Portal", lang)
        }
    }
}

public struct GameCatalogSource: Identifiable, Codable, Sendable, Hashable {
    public let id: String
    public var name: String
    public var kind: GameSourceKind
    public var urlString: String
    public var summary: String
    public var tag: String
    public var isBuiltInPreset: Bool
    public var isEnabled: Bool

    public init(
        id: String = UUID().uuidString,
        name: String,
        kind: GameSourceKind,
        urlString: String,
        summary: String,
        tag: String,
        isBuiltInPreset: Bool = false,
        isEnabled: Bool = false
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.urlString = urlString
        self.summary = summary
        self.tag = tag
        self.isBuiltInPreset = isBuiltInPreset
        self.isEnabled = isEnabled
    }

    public var url: URL? {
        URL(string: urlString.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}

public struct DiscoveredGameItem: Identifiable, Sendable, Hashable {
    public let id: String
    public let sourceID: String
    public let sourceName: String
    public let title: String
    public let summary: String
    public let engineHint: String?
    public let pageURL: URL
    public let directDownloadURL: URL?
    public let publishedAt: String?

    public init(
        id: String,
        sourceID: String,
        sourceName: String,
        title: String,
        summary: String,
        engineHint: String? = nil,
        pageURL: URL,
        directDownloadURL: URL? = nil,
        publishedAt: String? = nil
    ) {
        self.id = id
        self.sourceID = sourceID
        self.sourceName = sourceName
        self.title = title
        self.summary = summary
        self.engineHint = engineHint
        self.pageURL = pageURL
        self.directDownloadURL = directDownloadURL
        self.publishedAt = publishedAt
    }
}

public enum GameSourceCatalog {
    /// Curated free & open indie game portals/RSS feeds. Strictly ALL disabled by default (opt-in BYOS).
    public static func defaultPresets() -> [GameCatalogSource] {
        [
            GameCatalogSource(
                id: "itch-rpg-maker",
                name: "itch.io · Free RPG Maker",
                kind: .rssFeed,
                urlString: "https://itch.io/games/free/tag-rpg-maker.xml",
                summary: "Community free RPG Maker MV/MZ/VX/2k3 releases via official itch.io RSS.",
                tag: "RPG Maker",
                isBuiltInPreset: true,
                isEnabled: false
            ),
            GameCatalogSource(
                id: "itch-visual-novel",
                name: "itch.io · Free Visual Novels",
                kind: .rssFeed,
                urlString: "https://itch.io/games/free/tag-visual-novel.xml",
                summary: "Free indie visual novels (Ren'Py / Tyrano / HTML5 / KiriKiri) via official RSS.",
                tag: "Visual Novel",
                isBuiltInPreset: true,
                isEnabled: false
            ),
            GameCatalogSource(
                id: "itch-renpy",
                name: "itch.io · Free Ren'Py",
                kind: .rssFeed,
                urlString: "https://itch.io/games/free/tag-renpy.xml",
                summary: "Latest free Ren'Py releases via official itch.io XML feed.",
                tag: "Ren'Py",
                isBuiltInPreset: true,
                isEnabled: false
            ),
            GameCatalogSource(
                id: "itch-html5",
                name: "itch.io · Free HTML5 / Web",
                kind: .rssFeed,
                urlString: "https://itch.io/games/free/platform-web.xml",
                summary: "Lightweight web & downloadable HTML5/Construct titles via itch.io RSS.",
                tag: "HTML5",
                isBuiltInPreset: true,
                isEnabled: false
            ),
            GameCatalogSource(
                id: "portal-freem",
                name: "Freem! (ふりーむ！)",
                kind: .webPortal,
                urlString: "https://www.freem.ne.jp/",
                summary: "Long-running Japanese freeware RPG Maker, Wolf RPG, and ADV portal.",
                tag: "JP Freeware",
                isBuiltInPreset: true,
                isEnabled: false
            ),
            GameCatalogSource(
                id: "portal-novelgame",
                name: "NovelGame.jp (ノベルゲームコレクション)",
                kind: .webPortal,
                urlString: "https://novelgame.jp/",
                summary: "Japanese indie visual novel & TyranoBuilder showcase portal.",
                tag: "Tyrano / VN",
                isBuiltInPreset: true,
                isEnabled: false
            ),
            GameCatalogSource(
                id: "portal-plicy",
                name: "PLiCy",
                kind: .webPortal,
                urlString: "https://plicy.net/",
                summary: "Japanese free indie RPG Maker & browser game hosting community.",
                tag: "Indie RPG",
                isBuiltInPreset: true,
                isEnabled: false
            )
        ]
    }
}

public enum GameSourceError: LocalizedError, Sendable {
    case invalidSourceURL(String)
    case httpError(Int)
    case invalidCatalogFormat(String)

    public var errorDescription: String? {
        switch self {
        case .invalidSourceURL(let s):
            return "Invalid URL: \(s)"
        case .httpError(let code):
            return "Source returned HTTP \(code)"
        case .invalidCatalogFormat(let msg):
            return "Could not parse source feed: \(msg)"
        }
    }
}

public enum GameSourceParser {
    public static func fetchItems(for source: GameCatalogSource) async throws -> [DiscoveredGameItem] {
        if source.kind == .webPortal {
            return []
        }
        guard let url = source.url else {
            throw GameSourceError.invalidSourceURL(source.urlString)
        }

        var req = URLRequest(url: url)
        req.timeoutInterval = 20
        req.setValue("Mozilla/5.0 Playfolio/0.9", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: req)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw GameSourceError.httpError(http.statusCode)
        }

        switch source.kind {
        case .rssFeed:
            return parseRSS(data, source: source)
        case .jsonCatalog:
            return try parseJSONCatalog(data, source: source)
        case .webPortal:
            return []
        }
    }

    public static func parseRSS(_ data: Data, source: GameCatalogSource) -> [DiscoveredGameItem] {
        let delegate = RSSFeedXMLParser(source: source)
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        return delegate.items
    }

    public static func parseJSONCatalog(_ data: Data, source: GameCatalogSource) throws -> [DiscoveredGameItem] {
        struct RawItem: Decodable {
            let id: String?
            let title: String
            let summary: String?
            let description: String?
            let engine: String?
            let engineHint: String?
            let pageURL: String?
            let url: String?
            let downloadURL: String?
            let publishedAt: String?
        }

        struct Wrapper: Decodable {
            let items: [RawItem]
        }

        let decoder = JSONDecoder()
        let rawItems: [RawItem]
        if let wrapper = try? decoder.decode(Wrapper.self, from: data) {
            rawItems = wrapper.items
        } else if let list = try? decoder.decode([RawItem].self, from: data) {
            rawItems = list
        } else {
            throw GameSourceError.invalidCatalogFormat("Expected { \"items\": [...] } or [...] JSON array.")
        }

        return rawItems.enumerated().compactMap { idx, raw in
            let pageStr = raw.pageURL ?? raw.url ?? raw.downloadURL ?? source.urlString
            guard let pageURL = URL(string: pageStr) else { return nil }
            let dlURL = raw.downloadURL.flatMap { URL(string: $0) }
            let textSummary = stripHTML(raw.summary ?? raw.description ?? "")
            return DiscoveredGameItem(
                id: raw.id ?? "\(source.id)-\(idx)-\(raw.title)",
                sourceID: source.id,
                sourceName: source.name,
                title: raw.title.trimmingCharacters(in: .whitespacesAndNewlines),
                summary: textSummary,
                engineHint: raw.engineHint ?? raw.engine ?? (source.tag.isEmpty ? nil : source.tag),
                pageURL: pageURL,
                directDownloadURL: dlURL,
                publishedAt: raw.publishedAt
            )
        }
    }

    public static func stripHTML(_ raw: String) -> String {
        guard !raw.isEmpty else { return "" }
        var text = raw.replacingOccurrences(of: #"<[^>]+>"#, with: " ", options: .regularExpression)

        // Decode common named HTML entities
        let namedEntities: [(String, String)] = [
            ("&quot;", "\""),
            ("&apos;", "'"),
            ("&nbsp;", " "),
            ("&mdash;", "—"),
            ("&ndash;", "–"),
            ("&hellip;", "…"),
            ("&lt;", "<"),
            ("&gt;", ">"),
            ("&amp;", "&")
        ]
        for (entity, replacement) in namedEntities {
            text = text.replacingOccurrences(of: entity, with: replacement)
        }

        // Decode decimal numeric entities (e.g. &#039;, &#8217;)
        if let decRegex = try? NSRegularExpression(pattern: #"&#(\d+);"#) {
            let matches = decRegex.matches(in: text, range: NSRange(text.startIndex..., in: text))
            for match in matches.reversed() {
                if let fullRange = Range(match.range, in: text),
                   let codeRange = Range(match.range(at: 1), in: text),
                   let code = UInt32(text[codeRange]),
                   let scalar = UnicodeScalar(code) {
                    text.replaceSubrange(fullRange, with: String(scalar))
                }
            }
        }

        // Decode hex numeric entities (e.g. &#x27;, &#x2019;)
        if let hexRegex = try? NSRegularExpression(pattern: #"&#[xX]([0-9a-fA-F]+);"#) {
            let matches = hexRegex.matches(in: text, range: NSRange(text.startIndex..., in: text))
            for match in matches.reversed() {
                if let fullRange = Range(match.range, in: text),
                   let hexRange = Range(match.range(at: 1), in: text),
                   let code = UInt32(text[hexRange], radix: 16),
                   let scalar = UnicodeScalar(code) {
                    text.replaceSubrange(fullRange, with: String(scalar))
                }
            }
        }

        return text
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

private final class RSSFeedXMLParser: NSObject, XMLParserDelegate {
    let source: GameCatalogSource
    var items: [DiscoveredGameItem] = []

    private var insideItem = false
    private var currentElement = ""
    private var currentTitle = ""
    private var currentLink = ""
    private var currentDescription = ""
    private var currentPubDate = ""
    private var currentEnclosureURL = ""

    init(source: GameCatalogSource) {
        self.source = source
    }

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        let lower = elementName.lowercased()
        currentElement = lower
        if lower == "item" || lower == "entry" {
            insideItem = true
            currentTitle = ""
            currentLink = ""
            currentDescription = ""
            currentPubDate = ""
            currentEnclosureURL = ""
        } else if insideItem && lower == "enclosure", let url = attributeDict["url"] {
            currentEnclosureURL = url
        } else if insideItem && lower == "link", let href = attributeDict["href"], currentLink.isEmpty {
            currentLink = href
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        guard insideItem else { return }
        switch currentElement {
        case "title":
            currentTitle += string
        case "link":
            currentLink += string
        case "description", "summary", "content":
            currentDescription += string
        case "pubdate", "updated", "published":
            currentPubDate += string
        default:
            break
        }
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        let lower = elementName.lowercased()
        guard lower == "item" || lower == "entry" else {
            currentElement = ""
            return
        }
        insideItem = false
        let cleanTitle = GameSourceParser.stripHTML(currentTitle)
        let cleanLink = currentLink.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanTitle.isEmpty, let pageURL = URL(string: cleanLink) {
            let dlURL = currentEnclosureURL.isEmpty ? nil : URL(string: currentEnclosureURL.trimmingCharacters(in: .whitespacesAndNewlines))
            let item = DiscoveredGameItem(
                id: "\(source.id)-\(items.count)-\(pageURL.absoluteString)",
                sourceID: source.id,
                sourceName: source.name,
                title: cleanTitle,
                summary: GameSourceParser.stripHTML(currentDescription),
                engineHint: source.tag.isEmpty ? nil : source.tag,
                pageURL: pageURL,
                directDownloadURL: dlURL,
                publishedAt: currentPubDate.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            items.append(item)
        }
    }
}

public enum GameDirectDownloader {
    public static func download(
        from url: URL,
        onProgress: @escaping @Sendable (Double, String) -> Void
    ) async throws -> URL {
        let candidateName = sanitizedFileName(from: url)
        let downloader = FastFileDownloader()
        let tempFile = try await downloader.download(from: url, fileName: candidateName, onProgress: onProgress)
        // If server supplied a better filename with recognized extension (e.g. .zip/.7z/.rar/.swf/.exe)
        let knownExts = ["zip", "7z", "rar", "swf", "exe"]
        if !knownExts.contains(tempFile.pathExtension.lowercased()) {
            let zipFallback = tempFile.appendingPathExtension("zip")
            try? FileManager.default.moveItem(at: tempFile, to: zipFallback)
            return zipFallback
        }
        return tempFile
    }

    public static func sanitizedFileName(from url: URL) -> String {
        let last = url.lastPathComponent.trimmingCharacters(in: .whitespacesAndNewlines)
        if last.isEmpty || last == "/" {
            return "haku-download-\(UUID().uuidString.prefix(6)).zip"
        }
        return last.replacingOccurrences(of: "/", with: "_")
    }
}
