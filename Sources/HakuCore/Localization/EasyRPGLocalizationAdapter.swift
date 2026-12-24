import Foundation

// MARK: - EasyRPG GNU Gettext (.po) Codec

public struct EasyRPGPOEntry: Sendable, Equatable {
    public var msgctxt: String?
    public var msgid: String
    public var msgstr: String

    public init(msgctxt: String? = nil, msgid: String, msgstr: String = "") {
        self.msgctxt = msgctxt
        self.msgid = msgid
        self.msgstr = msgstr
    }
}

public enum EasyRPGPOCodec {
    public static func parse(_ text: String) -> [EasyRPGPOEntry] {
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")

        var entries: [EasyRPGPOEntry] = []
        var curCtxt: String?
        var curID: String?
        var curStr: String?
        enum Field { case none, ctxt, id, str }
        var active: Field = .none

        func flush() {
            if let id = curID, !id.isEmpty {
                entries.append(EasyRPGPOEntry(msgctxt: curCtxt, msgid: id, msgstr: curStr ?? ""))
            }
            curCtxt = nil
            curID = nil
            curStr = nil
            active = .none
        }

        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty {
                flush()
                continue
            }
            if line.hasPrefix("#") { continue }
            if line.hasPrefix("msgctxt ") {
                if curID != nil || curStr != nil { flush() }
                curCtxt = unquote(String(line.dropFirst(8)))
                active = .ctxt
            } else if line.hasPrefix("msgid ") {
                if curStr != nil { flush() }
                curID = unquote(String(line.dropFirst(6)))
                active = .id
            } else if line.hasPrefix("msgstr ") {
                curStr = unquote(String(line.dropFirst(7)))
                active = .str
            } else if line.hasPrefix("\"") {
                let piece = unquote(line)
                switch active {
                case .ctxt: curCtxt = (curCtxt ?? "") + piece
                case .id: curID = (curID ?? "") + piece
                case .str: curStr = (curStr ?? "") + piece
                case .none: break
                }
            }
        }
        flush()
        return entries
    }

    public static func serialize(entries: [EasyRPGPOEntry], languageCode: String, gameTitle: String) -> String {
        var lines: [String] = []
        lines.append("msgid \"\"")
        lines.append("msgstr \"\"")
        lines.append("\"Project-Id-Version: \(escape(gameTitle))\\n\"")
        lines.append("\"Language: \(languageCode)\\n\"")
        lines.append("\"MIME-Version: 1.0\\n\"")
        lines.append("\"Content-Type: text/plain; charset=UTF-8\\n\"")
        lines.append("\"Content-Transfer-Encoding: 8bit\\n\"")
        lines.append("")

        for entry in entries {
            if let ctx = entry.msgctxt, !ctx.isEmpty {
                lines.append("msgctxt \"\(escape(ctx))\"")
            }
            lines.append("msgid \"\(escape(entry.msgid))\"")
            lines.append("msgstr \"\(escape(entry.msgstr))\"")
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }

    public static func metaINI(languageName: String, languageCode: String) -> String {
        """
        [Language]
        Name=\(languageName)
        Description=Playfolio native localization (\(languageCode))
        Code=\(languageCode)
        """
    }

    private static func unquote(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("\"") && s.hasSuffix("\"") && s.count >= 2 {
            s.removeFirst()
            s.removeLast()
        }
        var out = ""
        var iter = s.makeIterator()
        while let ch = iter.next() {
            if ch == "\\", let next = iter.next() {
                switch next {
                case "n": out.append("\n")
                case "r": out.append("\r")
                case "t": out.append("\t")
                case "\"": out.append("\"")
                case "\\": out.append("\\")
                default:
                    out.append("\\")
                    out.append(next)
                }
            } else {
                out.append(ch)
            }
        }
        return out
    }

    private static func escape(_ raw: String) -> String {
        raw.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\r\n", with: "\\n")
            .replacingOccurrences(of: "\n", with: "\\n")
            .replacingOccurrences(of: "\t", with: "\\t")
    }
}

// MARK: - Pure-Swift EasyRPG LCF Binary Reader (LcfMapTree & LcfMapUnit)

enum LCFBinaryReader {
    static func readBER(from bytes: [UInt8], offset: inout Int) -> Int? {
        var result = 0
        var count = 0
        while offset < bytes.count && count < 5 {
            let b = bytes[offset]
            offset += 1
            result = (result << 7) | Int(b & 0x7F)
            count += 1
            if (b & 0x80) == 0 {
                return result
            }
        }
        return nil
    }

    static func decodeString(_ data: Data) -> String {
        if let s = String(data: data, encoding: .utf8) { return s }
        let sjis = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.shiftJIS.rawValue)))
        if let s = String(data: data, encoding: sjis) { return s }
        let gbk = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)))
        if let s = String(data: data, encoding: gbk) { return s }
        return String(data: data, encoding: .windowsCP1252) ?? ""
    }

    /// Reads map names from `RPG_RT.lmt`.
    static func readMapNames(from data: Data) -> [(mapID: Int, name: String)] {
        let bytes = [UInt8](data)
        var offset = 0
        guard let headerLen = readBER(from: bytes, offset: &offset), offset + headerLen <= bytes.count else { return [] }
        let header = String(decoding: bytes[offset..<(offset + headerLen)], as: UTF8.self)
        guard header == "LcfMapTree" else { return [] }
        offset += headerLen

        guard let mapCount = readBER(from: bytes, offset: &offset), mapCount >= 0 else { return [] }
        var results: [(Int, String)] = []

        for _ in 0..<mapCount {
            guard let mapID = readBER(from: bytes, offset: &offset) else { break }
            var mapName = ""
            while offset < bytes.count {
                guard let chunkID = readBER(from: bytes, offset: &offset) else { return results }
                if chunkID == 0 { break }
                guard let chunkLen = readBER(from: bytes, offset: &offset), offset + chunkLen <= bytes.count else { return results }
                let slice = Data(bytes[offset..<(offset + chunkLen)])
                offset += chunkLen
                if chunkID == 0x01 {
                    mapName = decodeString(slice)
                }
            }
            if !mapName.isEmpty {
                results.append((mapID, mapName))
            }
        }
        return results
    }

    /// Reads Show Message (10110/20110) and Show Choices (10140) from `MapXXXX.lmu`.
    static func readMapMessages(from data: Data) -> [(context: String, text: String)] {
        let bytes = [UInt8](data)
        var offset = 0
        guard let headerLen = readBER(from: bytes, offset: &offset), offset + headerLen <= bytes.count else { return [] }
        let header = String(decoding: bytes[offset..<(offset + headerLen)], as: UTF8.self)
        guard header == "LcfMapUnit" else { return [] }
        offset += headerLen

        var messages: [(String, String)] = []
        while offset < bytes.count {
            guard let chunkID = readBER(from: bytes, offset: &offset) else { break }
            if chunkID == 0 { break }
            guard let chunkLen = readBER(from: bytes, offset: &offset), offset + chunkLen <= bytes.count else { break }
            let end = offset + chunkLen
            if chunkID == 0x51 {
                let eventsBytes = Array(bytes[offset..<end])
                parseEvents(eventsBytes, out: &messages)
            }
            offset = end
        }
        return messages
    }

    private static func parseEvents(_ bytes: [UInt8], out: inout [(String, String)]) {
        var offset = 0
        guard let eventCount = readBER(from: bytes, offset: &offset), eventCount >= 0 else { return }
        for _ in 0..<eventCount {
            guard let eventID = readBER(from: bytes, offset: &offset) else { return }
            while offset < bytes.count {
                guard let chunkID = readBER(from: bytes, offset: &offset) else { return }
                if chunkID == 0 { break }
                guard let chunkLen = readBER(from: bytes, offset: &offset), offset + chunkLen <= bytes.count else { return }
                let end = offset + chunkLen
                if chunkID == 0x05 {
                    parsePages(Array(bytes[offset..<end]), eventID: eventID, out: &out)
                }
                offset = end
            }
        }
    }

    private static func parsePages(_ bytes: [UInt8], eventID: Int, out: inout [(String, String)]) {
        var offset = 0
        guard let pageCount = readBER(from: bytes, offset: &offset), pageCount >= 0 else { return }
        for _ in 0..<pageCount {
            guard let pageID = readBER(from: bytes, offset: &offset) else { return }
            while offset < bytes.count {
                guard let chunkID = readBER(from: bytes, offset: &offset) else { return }
                if chunkID == 0 { break }
                guard let chunkLen = readBER(from: bytes, offset: &offset), offset + chunkLen <= bytes.count else { return }
                let end = offset + chunkLen
                if chunkID == 0x34 {
                    parseEventCommands(Array(bytes[offset..<end]), eventID: eventID, pageID: pageID, out: &out)
                }
                offset = end
            }
        }
    }

    private static func parseEventCommands(_ bytes: [UInt8], eventID: Int, pageID: Int, out: inout [(String, String)]) {
        var offset = 0
        var commands: [(code: Int, text: String)] = []
        while offset < bytes.count {
            guard let code = readBER(from: bytes, offset: &offset) else { break }
            if code == 0 { break }
            guard let _ = readBER(from: bytes, offset: &offset) else { break } // indent
            guard let strLen = readBER(from: bytes, offset: &offset), offset + strLen <= bytes.count else { break }
            let text = decodeString(Data(bytes[offset..<(offset + strLen)]))
            offset += strLen
            guard let paramCount = readBER(from: bytes, offset: &offset), paramCount >= 0 else { break }
            for _ in 0..<paramCount {
                guard readBER(from: bytes, offset: &offset) != nil else { return }
            }
            commands.append((code, text))
        }

        var i = 0
        while i < commands.count {
            let cmd = commands[i]
            if cmd.code == 10110 {
                var lines = [cmd.text]
                var j = i + 1
                while j < commands.count && commands[j].code == 20110 {
                    lines.append(commands[j].text)
                    j += 1
                }
                let joined = lines.joined(separator: "\n")
                out.append(("EV\(eventID)_P\(pageID)_L\(i)", joined))
                i = j
                continue
            }
            if cmd.code == 10140 {
                let choices = cmd.text.components(separatedBy: "/")
                for (cIdx, choice) in choices.enumerated() where !choice.trimmingCharacters(in: .whitespaces).isEmpty {
                    out.append(("EV\(eventID)_P\(pageID)_C\(i)_\(cIdx)", choice))
                }
            }
            i += 1
        }
    }
}

// MARK: - Adapter: EasyRPG (RPG Maker 2000 / 2003)

enum EasyRPGAdapter {
    static func extract(game: GameEntry, rootURL: URL, targetLanguage: TranslationLanguageCode) throws -> LocalizationPackage {
        let fm = FileManager.default
        var sections: [LocalizationSection] = []
        var glossary: [LocalizationGlossaryEntry] = []
        var counter = 0

        func nextID(_ prefix: String) -> String {
            counter += 1
            return String(format: "%@_%04d", prefix, counter)
        }

        // Prefer existing .po files in Language/ or root
        let existingPOFiles = ScriptTextLoader.enumerateFiles(under: rootURL, extensions: ["po"])
        if !existingPOFiles.isEmpty {
            var seenFiles: Set<String> = []
            for poURL in existingPOFiles {
                let poName = poURL.lastPathComponent
                guard seenFiles.insert(poName).inserted,
                      let loaded = ScriptTextLoader.load(url: poURL) else { continue }
                let entries = EasyRPGPOCodec.parse(loaded.text)
                var segs: [LocalizationSegment] = []
                for entry in entries where ScriptTextLoader.isMeaningful(entry.msgid) {
                    segs.append(LocalizationSegment(
                        id: nextID("PO"),
                        sectionID: poName,
                        sourceText: entry.msgid,
                        controlTokens: LocalizationControlTokenExtractor.extractTokens(from: entry.msgid, adapter: .easyRPG),
                        locator: .easyRPGPO(poFileName: poName, msgctxt: entry.msgctxt, msgid: entry.msgid)
                    ))
                }
                if !segs.isEmpty {
                    sections.append(LocalizationSection(id: poName, title: poName, segments: segs))
                }
            }
        } else {
            // Fall back to direct LCF binary extraction -> emits Language/<lang>/*.po without touching original binaries!
            let lmtURL = rootURL.appendingPathComponent("RPG_RT.lmt")
            var mapNames: [Int: String] = [:]
            if let lmtData = try? Data(contentsOf: lmtURL) {
                let pairs = LCFBinaryReader.readMapNames(from: lmtData)
                var segs: [LocalizationSegment] = []
                for (mapID, name) in pairs {
                    mapNames[mapID] = name
                    if ScriptTextLoader.isMeaningful(name) {
                        if glossary.count < 80 {
                            glossary.append(LocalizationGlossaryEntry(id: "g_\(glossary.count + 1)", source: name, category: "地图"))
                        }
                        segs.append(LocalizationSegment(
                            id: nextID("LMT"),
                            sectionID: "RPG_RT.lmt.po",
                            sourceText: name,
                            controlTokens: LocalizationControlTokenExtractor.extractTokens(from: name, adapter: .easyRPG),
                            locator: .easyRPGPO(poFileName: "RPG_RT.lmt.po", msgctxt: "map_\(mapID)", msgid: name)
                        ))
                    }
                }
                if !segs.isEmpty {
                    sections.append(LocalizationSection(id: "RPG_RT.lmt.po", title: "Map Names (RPG_RT.lmt.po)", segments: segs))
                }
            }

            let mapFiles = ((try? fm.contentsOfDirectory(at: rootURL, includingPropertiesForKeys: nil)) ?? [])
                .filter { $0.pathExtension.lowercased() == "lmu" }
                .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            for mapURL in mapFiles {
                guard let data = try? Data(contentsOf: mapURL) else { continue }
                let msgs = LCFBinaryReader.readMapMessages(from: data)
                let poName = "\(mapURL.lastPathComponent).po"
                var segs: [LocalizationSegment] = []
                for (ctx, text) in msgs where ScriptTextLoader.isMeaningful(text) {
                    segs.append(LocalizationSegment(
                        id: nextID("LMU"),
                        sectionID: poName,
                        sourceText: text,
                        controlTokens: LocalizationControlTokenExtractor.extractTokens(from: text, adapter: .easyRPG),
                        locator: .easyRPGPO(poFileName: poName, msgctxt: ctx, msgid: text)
                    ))
                }
                if !segs.isEmpty {
                    sections.append(LocalizationSection(id: poName, title: poName, segments: segs))
                }
            }
        }

        if sections.isEmpty {
            throw NativeLocalizationError.noTranslatableTextFound
        }

        return LocalizationPackage(
            gameID: game.id,
            gameTitle: game.displayTitle,
            engine: game.engine,
            adapter: .easyRPG,
            targetLanguage: targetLanguage,
            glossary: glossary,
            sections: sections,
            warnings: [
                L10n.t(
                    "EasyRPG 汉化将写入副本的 Language/ 子目录（官方无损 .po 语言包），不修改原版 RPG_RT / Map*.lmu 二进制；启动后在 EasyRPG 菜单选择 Language 即可切换。",
                    "EasyRPG patches write standard UTF-8 .po files under Language/ inside the clone without touching RPG_RT/Map*.lmu binaries. Switch via EasyRPG's Language menu.",
                    .zhHans
                )
            ]
        )
    }

    static func applyPatch(
        package: LocalizationPackage,
        translations: [String: String],
        clonedRootURL: URL
    ) throws -> (applied: Int, files: Int) {
        let langCode = easyRPGLangFolderName(package.targetLanguage)
        let langDir = clonedRootURL
            .appendingPathComponent("Language", isDirectory: true)
            .appendingPathComponent(langCode, isDirectory: true)
        try FileManager.default.createDirectory(at: langDir, withIntermediateDirectories: true)

        var entriesByFile: [String: [EasyRPGPOEntry]] = [:]
        var applied = 0

        for seg in package.allSegments {
            guard case .easyRPGPO(let poFileName, let msgctxt, let msgid) = seg.locator else { continue }
            guard let translated = translations[seg.id], translated != seg.sourceText else { continue }
            entriesByFile[poFileName, default: []].append(EasyRPGPOEntry(msgctxt: msgctxt, msgid: msgid, msgstr: translated))
            applied += 1
        }

        guard applied > 0 else { return (0, 0) }

        let metaURL = langDir.appendingPathComponent("meta.ini")
        let metaText = EasyRPGPOCodec.metaINI(
            languageName: package.targetLanguage.localizedName(.zhHans),
            languageCode: langCode
        )
        try metaText.write(to: metaURL, atomically: true, encoding: .utf8)

        var patchedFiles = 0
        for (fileName, entries) in entriesByFile.sorted(by: { $0.key < $1.key }) {
            let poText = EasyRPGPOCodec.serialize(
                entries: entries,
                languageCode: langCode,
                gameTitle: package.gameTitle
            )
            let outURL = langDir.appendingPathComponent(fileName)
            try poText.write(to: outURL, atomically: true, encoding: .utf8)
            patchedFiles += 1
        }

        return (applied, patchedFiles)
    }

    private static func easyRPGLangFolderName(_ code: TranslationLanguageCode) -> String {
        switch code {
        case .zhHans: "zh_CN"
        case .zhHant: "zh_TW"
        case .english: "en"
        case .japanese: "ja"
        case .korean: "ko"
        case .auto: "zh_CN"
        }
    }
}
