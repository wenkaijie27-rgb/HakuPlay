import Foundation

// MARK: - Lossless Pure-Swift Ruby Marshal 4.8 Codec

public enum RubyMarshalError: LocalizedError, Sendable {
    case invalidHeader
    case unexpectedEOF
    case unsupportedTag(UInt8)
    case invalidIndex(Int)

    public var errorDescription: String? {
        switch self {
        case .invalidHeader: return "Invalid Ruby Marshal 4.8 header (expected 0x04 0x08)."
        case .unexpectedEOF: return "Unexpected end of Ruby Marshal stream."
        case .unsupportedTag(let tag): return String(format: "Unsupported Ruby Marshal tag: 0x%02X", tag)
        case .invalidIndex(let idx): return "Invalid Ruby Marshal table index: \(idx)"
        }
    }
}

public final class RubyMarshalDocument: @unchecked Sendable {
    public var root: RubyMarshalNode
    public var symbols: [String]

    public init(root: RubyMarshalNode, symbols: [String]) {
        self.root = root
        self.symbols = symbols
    }

    public func symbolName(of node: RubyMarshalNode) -> String? {
        switch node {
        case .symbol(let s): return s
        case .symlink(let idx):
            guard idx >= 0 && idx < symbols.count else { return nil }
            return symbols[idx]
        default:
            return nil
        }
    }

    public func node(at path: [Int]) -> RubyMarshalNode? {
        var current = root
        for idx in path {
            guard let child = childNode(of: current, at: idx) else { return nil }
            current = child
        }
        return current
    }

    public func stringValue(at path: [Int]) -> String? {
        guard let target = node(at: path) else { return nil }
        return Self.decodeString(from: target, symbols: symbols)
    }

    @discardableResult
    public func setStringValue(_ newValue: String, at path: [Int]) -> Bool {
        if path.isEmpty {
            return Self.replaceString(in: &root, with: newValue, symbols: &symbols)
        }
        return mutateNode(in: &root, path: path[...], newValue: newValue)
    }

    /// Walks all nodes matching `path`, returning object-instance variable `(name, childIndex)` pairs.
    public func ivars(of node: RubyMarshalNode) -> [(index: Int, name: String, value: RubyMarshalNode)] {
        let pairs: [(RubyMarshalNode, RubyMarshalNode)]
        switch node {
        case .object(_, let iv): pairs = iv
        case .ivar(_, let iv): pairs = iv
        case .userDefined(_, _, let iv): pairs = iv ?? []
        case .userClass(_, let base): return ivars(of: base)
        case .extended(_, let base): return ivars(of: base)
        default: return []
        }
        return pairs.enumerated().compactMap { offset, pair in
            guard let name = symbolName(of: pair.0) else { return nil }
            return (offset, name, pair.1)
        }
    }

    public func childNode(of node: RubyMarshalNode, at index: Int) -> RubyMarshalNode? {
        switch node {
        case .array(let items):
            return (index >= 0 && index < items.count) ? items[index] : nil
        case .object(_, let pairs):
            return (index >= 0 && index < pairs.count) ? pairs[index].1 : nil
        case .ivar(let inner, _):
            return index == 0 ? inner : nil
        case .hash(let pairs):
            let entryIdx = index / 2
            guard entryIdx >= 0 && entryIdx < pairs.count else { return nil }
            return (index % 2 == 0) ? pairs[entryIdx].0 : pairs[entryIdx].1
        case .hashDefault(let pairs, let def):
            let entryIdx = index / 2
            if entryIdx >= 0 && entryIdx < pairs.count {
                return (index % 2 == 0) ? pairs[entryIdx].0 : pairs[entryIdx].1
            }
            return index == pairs.count * 2 ? def : nil
        case .struct(_, let members):
            return (index >= 0 && index < members.count) ? members[index].1 : nil
        case .userMarshal(_, let val):
            return index == 0 ? val : nil
        case .extended(_, let base):
            return index == 0 ? base : nil
        case .userClass(_, let base):
            return index == 0 ? base : nil
        default:
            return nil
        }
    }

    private func mutateNode(in node: inout RubyMarshalNode, path: ArraySlice<Int>, newValue: String) -> Bool {
        guard let head = path.first else {
            return Self.replaceString(in: &node, with: newValue, symbols: &symbols)
        }
        let tail = path.dropFirst()
        switch node {
        case .array(var items):
            guard head >= 0 && head < items.count else { return false }
            let ok = mutateNode(in: &items[head], path: tail, newValue: newValue)
            if ok { node = .array(items) }
            return ok
        case .object(let cls, var pairs):
            guard head >= 0 && head < pairs.count else { return false }
            let ok = mutateNode(in: &pairs[head].1, path: tail, newValue: newValue)
            if ok { node = .object(classNode: cls, ivars: pairs) }
            return ok
        case .ivar(var inner, let iv):
            guard head == 0 else { return false }
            let ok = mutateNode(in: &inner, path: tail, newValue: newValue)
            if ok { node = .ivar(inner: inner, ivars: iv) }
            return ok
        case .hash(var pairs):
            let entryIdx = head / 2
            guard entryIdx >= 0 && entryIdx < pairs.count else { return false }
            let ok: Bool
            if head % 2 == 0 {
                ok = mutateNode(in: &pairs[entryIdx].0, path: tail, newValue: newValue)
            } else {
                ok = mutateNode(in: &pairs[entryIdx].1, path: tail, newValue: newValue)
            }
            if ok { node = .hash(pairs) }
            return ok
        case .hashDefault(var pairs, var def):
            let entryIdx = head / 2
            let ok: Bool
            if entryIdx >= 0 && entryIdx < pairs.count {
                if head % 2 == 0 {
                    ok = mutateNode(in: &pairs[entryIdx].0, path: tail, newValue: newValue)
                } else {
                    ok = mutateNode(in: &pairs[entryIdx].1, path: tail, newValue: newValue)
                }
            } else if head == pairs.count * 2 {
                ok = mutateNode(in: &def, path: tail, newValue: newValue)
            } else {
                return false
            }
            if ok { node = .hashDefault(pairs, defaultValue: def) }
            return ok
        case .struct(let cls, var members):
            guard head >= 0 && head < members.count else { return false }
            let ok = mutateNode(in: &members[head].1, path: tail, newValue: newValue)
            if ok { node = .struct(classNode: cls, members: members) }
            return ok
        case .userMarshal(let cls, var val):
            guard head == 0 else { return false }
            let ok = mutateNode(in: &val, path: tail, newValue: newValue)
            if ok { node = .userMarshal(classNode: cls, value: val) }
            return ok
        case .extended(let mod, var base):
            guard head == 0 else { return false }
            let ok = mutateNode(in: &base, path: tail, newValue: newValue)
            if ok { node = .extended(moduleNode: mod, base: base) }
            return ok
        case .userClass(let cls, var base):
            guard head == 0 else { return false }
            let ok = mutateNode(in: &base, path: tail, newValue: newValue)
            if ok { node = .userClass(classNode: cls, base: base) }
            return ok
        default:
            return false
        }
    }

    private static func decodeString(from node: RubyMarshalNode, symbols: [String]) -> String? {
        switch node {
        case .ivar(let inner, let ivars):
            guard case .rawString(let bytes) = inner else { return nil }
            let isUTF8 = ivars.contains { pair in
                let sym = symbolNameStatic(pair.0, symbols: symbols)
                if sym == "E" {
                    if case .bool(true) = pair.1 { return true }
                }
                return false
            }
            if isUTF8, let s = String(data: bytes, encoding: .utf8) { return s }
            return decodeBytesFallback(bytes)
        case .rawString(let bytes):
            return decodeBytesFallback(bytes)
        default:
            return nil
        }
    }

    private static func decodeBytesFallback(_ data: Data) -> String? {
        if let s = String(data: data, encoding: .utf8) { return s }
        let sjis = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.shiftJIS.rawValue)))
        if let s = String(data: data, encoding: sjis) { return s }
        let gbk = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)))
        if let s = String(data: data, encoding: gbk) { return s }
        return String(data: data, encoding: .windowsCP1252)
    }

    private static func symbolNameStatic(_ node: RubyMarshalNode, symbols: [String]) -> String? {
        switch node {
        case .symbol(let s): return s
        case .symlink(let i): return (i >= 0 && i < symbols.count) ? symbols[i] : nil
        default: return nil
        }
    }

    private static func replaceString(in node: inout RubyMarshalNode, with newValue: String, symbols: inout [String]) -> Bool {
        let utf8Bytes = Data(newValue.utf8)
        switch node {
        case .rawString:
            // Preserve exact node structure (do NOT turn rawString into ivar wrapper, which would shift object link indices).
            node = .rawString(utf8Bytes)
            return true
        case .ivar(let inner, var ivars):
            guard case .rawString = inner else { return false }
            // Mark encoding :E => true (UTF-8) when existing encoding ivar exists so RGSS3 / Ruby loads CJK cleanly.
            var updatedE = false
            for i in 0..<ivars.count {
                if let sym = symbolNameStatic(ivars[i].0, symbols: symbols), sym == "E" {
                    ivars[i].1 = .bool(true)
                    updatedE = true
                }
            }
            if !updatedE {
                // Only reuse existing :E symlink if already present in table (never shift symbol indices).
                if let eIdx = symbols.firstIndex(of: "E") {
                    ivars.append((.symlink(eIdx), .bool(true)))
                }
            }
            node = .ivar(inner: .rawString(utf8Bytes), ivars: ivars)
            return true
        default:
            return false
        }
    }
}

public indirect enum RubyMarshalNode: Sendable {
    case `nil`
    case bool(Bool)
    case fixnum(Int64)
    case symbol(String)
    case symlink(Int)
    case objectLink(Int)
    case rawString(Data)
    case ivar(inner: RubyMarshalNode, ivars: [(RubyMarshalNode, RubyMarshalNode)])
    case array([RubyMarshalNode])
    case hash([(RubyMarshalNode, RubyMarshalNode)])
    case hashDefault([(RubyMarshalNode, RubyMarshalNode)], defaultValue: RubyMarshalNode)
    case object(classNode: RubyMarshalNode, ivars: [(RubyMarshalNode, RubyMarshalNode)])
    case userDefined(classNode: RubyMarshalNode, data: Data, ivars: [(RubyMarshalNode, RubyMarshalNode)]?)
    case userMarshal(classNode: RubyMarshalNode, value: RubyMarshalNode)
    case `struct`(classNode: RubyMarshalNode, members: [(RubyMarshalNode, RubyMarshalNode)])
    case float(Data)
    case bignum(sign: UInt8, words: Data)
    case regexp(pattern: Data, options: UInt8)
    case classRef(Data)
    case moduleRef(Data)
    case moduleOld(Data)
    case extended(moduleNode: RubyMarshalNode, base: RubyMarshalNode)
    case userClass(classNode: RubyMarshalNode, base: RubyMarshalNode)
}

public enum RubyMarshalCodec {
    public static func decode(_ data: Data) throws -> RubyMarshalDocument {
        var reader = MarshalReader(bytes: [UInt8](data))
        guard reader.remaining >= 2 else { throw RubyMarshalError.unexpectedEOF }
        let major = try reader.readByte()
        let minor = try reader.readByte()
        guard major == 4 && minor == 8 else { throw RubyMarshalError.invalidHeader }
        let root = try reader.readValue()
        return RubyMarshalDocument(root: root, symbols: reader.symbols)
    }

    public static func encode(_ document: RubyMarshalDocument) -> Data {
        var writer = MarshalWriter()
        writer.bytes.append(4)
        writer.bytes.append(8)
        writer.writeValue(document.root)
        return Data(writer.bytes)
    }

    private struct MarshalReader {
        let bytes: [UInt8]
        var offset: Int = 0
        var symbols: [String] = []

        var remaining: Int { bytes.count - offset }

        mutating func readByte() throws -> UInt8 {
            guard offset < bytes.count else { throw RubyMarshalError.unexpectedEOF }
            let b = bytes[offset]
            offset += 1
            return b
        }

        mutating func readBytes(_ count: Int) throws -> Data {
            guard count >= 0 && offset + count <= bytes.count else { throw RubyMarshalError.unexpectedEOF }
            let slice = bytes[offset..<(offset + count)]
            offset += count
            return Data(slice)
        }

        mutating func readFixnum() throws -> Int64 {
            let c = Int8(bitPattern: try readByte())
            if c == 0 { return 0 }
            if c > 0 {
                if c > 4 { return Int64(c - 5) }
                let len = Int(c)
                var val: Int64 = 0
                for i in 0..<len {
                    val |= Int64(try readByte()) << (i * 8)
                }
                return val
            } else {
                if c < -4 { return Int64(c + 5) }
                let len = Int(-c)
                var val: Int64 = -1
                for i in 0..<len {
                    val &= ~(Int64(0xFF) << (i * 8))
                    val |= Int64(try readByte()) << (i * 8)
                }
                return val
            }
        }

        mutating func readRawStringBytes() throws -> Data {
            let len = Int(try readFixnum())
            return try readBytes(len)
        }

        mutating func readPairs() throws -> [(RubyMarshalNode, RubyMarshalNode)] {
            let count = Int(try readFixnum())
            var pairs: [(RubyMarshalNode, RubyMarshalNode)] = []
            pairs.reserveCapacity(max(0, count))
            for _ in 0..<count {
                let k = try readValue()
                let v = try readValue()
                pairs.append((k, v))
            }
            return pairs
        }

        mutating func readValue() throws -> RubyMarshalNode {
            let tag = try readByte()
            switch tag {
            case UInt8(ascii: "0"): return .nil
            case UInt8(ascii: "T"): return .bool(true)
            case UInt8(ascii: "F"): return .bool(false)
            case UInt8(ascii: "i"): return .fixnum(try readFixnum())
            case UInt8(ascii: ":"):
                let data = try readRawStringBytes()
                let s = String(decoding: data, as: UTF8.self)
                symbols.append(s)
                return .symbol(s)
            case UInt8(ascii: ";"):
                return .symlink(Int(try readFixnum()))
            case UInt8(ascii: "@"):
                return .objectLink(Int(try readFixnum()))
            case UInt8(ascii: "\""):
                return .rawString(try readRawStringBytes())
            case UInt8(ascii: "I"):
                let inner = try readValue()
                let ivars = try readPairs()
                return .ivar(inner: inner, ivars: ivars)
            case UInt8(ascii: "["):
                let count = Int(try readFixnum())
                var arr: [RubyMarshalNode] = []
                arr.reserveCapacity(max(0, count))
                for _ in 0..<count { arr.append(try readValue()) }
                return .array(arr)
            case UInt8(ascii: "{"):
                return .hash(try readPairs())
            case UInt8(ascii: "}"):
                let pairs = try readPairs()
                let def = try readValue()
                return .hashDefault(pairs, defaultValue: def)
            case UInt8(ascii: "o"):
                let cls = try readValue()
                let ivars = try readPairs()
                return .object(classNode: cls, ivars: ivars)
            case UInt8(ascii: "u"):
                let cls = try readValue()
                let raw = try readRawStringBytes()
                return .userDefined(classNode: cls, data: raw, ivars: nil)
            case UInt8(ascii: "U"):
                let cls = try readValue()
                let val = try readValue()
                return .userMarshal(classNode: cls, value: val)
            case UInt8(ascii: "S"):
                let cls = try readValue()
                let members = try readPairs()
                return .struct(classNode: cls, members: members)
            case UInt8(ascii: "f"):
                return .float(try readRawStringBytes())
            case UInt8(ascii: "l"):
                let sign = try readByte()
                let wordCount = Int(try readFixnum())
                let raw = try readBytes(wordCount * 2)
                return .bignum(sign: sign, words: raw)
            case UInt8(ascii: "/"):
                let pattern = try readRawStringBytes()
                let opts = try readByte()
                return .regexp(pattern: pattern, options: opts)
            case UInt8(ascii: "c"):
                return .classRef(try readRawStringBytes())
            case UInt8(ascii: "m"):
                return .moduleRef(try readRawStringBytes())
            case UInt8(ascii: "M"):
                return .moduleOld(try readRawStringBytes())
            case UInt8(ascii: "e"):
                let mod = try readValue()
                let base = try readValue()
                return .extended(moduleNode: mod, base: base)
            case UInt8(ascii: "C"):
                let cls = try readValue()
                let base = try readValue()
                return .userClass(classNode: cls, base: base)
            default:
                throw RubyMarshalError.unsupportedTag(tag)
            }
        }
    }

    private struct MarshalWriter {
        var bytes: [UInt8] = []

        mutating func writeFixnum(_ value: Int64) {
            if value == 0 {
                bytes.append(0)
            } else if value > 0 && value < 123 {
                bytes.append(UInt8(value + 5))
            } else if value < 0 && value > -124 {
                bytes.append(UInt8(bitPattern: Int8(value - 5)))
            } else if value > 0 {
                var tmp = value
                var buf: [UInt8] = []
                while tmp > 0 {
                    buf.append(UInt8(tmp & 0xFF))
                    tmp >>= 8
                }
                bytes.append(UInt8(buf.count))
                bytes.append(contentsOf: buf)
            } else {
                var tmp = value
                var buf: [UInt8] = []
                for _ in 0..<4 {
                    buf.append(UInt8(tmp & 0xFF))
                    tmp >>= 8
                    if tmp == -1 && (buf.last! & 0x80) != 0 { break }
                }
                bytes.append(UInt8(bitPattern: Int8(-buf.count)))
                bytes.append(contentsOf: buf)
            }
        }

        mutating func writeRawBytes(_ data: Data) {
            writeFixnum(Int64(data.count))
            bytes.append(contentsOf: data)
        }

        mutating func writePairs(_ pairs: [(RubyMarshalNode, RubyMarshalNode)]) {
            writeFixnum(Int64(pairs.count))
            for (k, v) in pairs {
                writeValue(k)
                writeValue(v)
            }
        }

        mutating func writeValue(_ node: RubyMarshalNode) {
            switch node {
            case .nil: bytes.append(UInt8(ascii: "0"))
            case .bool(true): bytes.append(UInt8(ascii: "T"))
            case .bool(false): bytes.append(UInt8(ascii: "F"))
            case .fixnum(let v):
                bytes.append(UInt8(ascii: "i"))
                writeFixnum(v)
            case .symbol(let s):
                bytes.append(UInt8(ascii: ":"))
                writeRawBytes(Data(s.utf8))
            case .symlink(let idx):
                bytes.append(UInt8(ascii: ";"))
                writeFixnum(Int64(idx))
            case .objectLink(let idx):
                bytes.append(UInt8(ascii: "@"))
                writeFixnum(Int64(idx))
            case .rawString(let data):
                bytes.append(UInt8(ascii: "\""))
                writeRawBytes(data)
            case .ivar(let inner, let ivars):
                bytes.append(UInt8(ascii: "I"))
                writeValue(inner)
                writePairs(ivars)
            case .array(let items):
                bytes.append(UInt8(ascii: "["))
                writeFixnum(Int64(items.count))
                for item in items { writeValue(item) }
            case .hash(let pairs):
                bytes.append(UInt8(ascii: "{"))
                writePairs(pairs)
            case .hashDefault(let pairs, let def):
                bytes.append(UInt8(ascii: "}"))
                writePairs(pairs)
                writeValue(def)
            case .object(let cls, let ivars):
                bytes.append(UInt8(ascii: "o"))
                writeValue(cls)
                writePairs(ivars)
            case .userDefined(let cls, let data, _):
                bytes.append(UInt8(ascii: "u"))
                writeValue(cls)
                writeRawBytes(data)
            case .userMarshal(let cls, let val):
                bytes.append(UInt8(ascii: "U"))
                writeValue(cls)
                writeValue(val)
            case .struct(let cls, let members):
                bytes.append(UInt8(ascii: "S"))
                writeValue(cls)
                writePairs(members)
            case .float(let data):
                bytes.append(UInt8(ascii: "f"))
                writeRawBytes(data)
            case .bignum(let sign, let words):
                bytes.append(UInt8(ascii: "l"))
                bytes.append(sign)
                writeFixnum(Int64(words.count / 2))
                bytes.append(contentsOf: words)
            case .regexp(let pattern, let opts):
                bytes.append(UInt8(ascii: "/"))
                writeRawBytes(pattern)
                bytes.append(opts)
            case .classRef(let data):
                bytes.append(UInt8(ascii: "c"))
                writeRawBytes(data)
            case .moduleRef(let data):
                bytes.append(UInt8(ascii: "m"))
                writeRawBytes(data)
            case .moduleOld(let data):
                bytes.append(UInt8(ascii: "M"))
                writeRawBytes(data)
            case .extended(let mod, let base):
                bytes.append(UInt8(ascii: "e"))
                writeValue(mod)
                writeValue(base)
            case .userClass(let cls, let base):
                bytes.append(UInt8(ascii: "C"))
                writeValue(cls)
                writeValue(base)
            }
        }
    }
}

// MARK: - Adapter: RPG Maker XP / VX / VX Ace (RGSS1/2/3)

enum RPGMakerRGSSAdapter {
    private static let dataExtensions: Set<String> = ["rxdata", "rvdata", "rvdata2"]
    private static let encryptedExtensions: Set<String> = ["rgssad", "rgss2a", "rgss3a"]

    static func locateDataDirectory(rootURL: URL) -> URL? {
        let fm = FileManager.default
        guard let children = try? fm.contentsOfDirectory(at: rootURL, includingPropertiesForKeys: [.isDirectoryKey]) else { return nil }
        for child in children where child.lastPathComponent.lowercased() == "data" {
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: child.path, isDirectory: &isDir), isDir.boolValue {
                return child
            }
        }
        return nil
    }

    static func detectEncryptedArchive(rootURL: URL) -> String? {
        guard let items = try? FileManager.default.contentsOfDirectory(at: rootURL, includingPropertiesForKeys: nil) else { return nil }
        return items.first { encryptedExtensions.contains($0.pathExtension.lowercased()) }?.lastPathComponent
    }

    static func extract(game: GameEntry, rootURL: URL, targetLanguage: TranslationLanguageCode) throws -> LocalizationPackage {
        let fm = FileManager.default
        let dataDir = locateDataDirectory(rootURL: rootURL)
        let dataFiles: [URL] = dataDir.flatMap { dir in
            try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
        }?.filter { url in
            let ext = url.pathExtension.lowercased()
            let base = url.deletingPathExtension().lastPathComponent.lowercased()
            return dataExtensions.contains(ext) && base != "scripts"
        } ?? []

        if dataFiles.isEmpty {
            if let archiveName = detectEncryptedArchive(rootURL: rootURL) {
                throw NativeLocalizationError.encryptedArchive(
                    engine: .rpgMakerRGSS,
                    archiveName: archiveName,
                    detailZh: "未发现解包后的明文 Data/*.rxdata|.rvdata|.rvdata2 文件。",
                    detailEn: "No unpacked plaintext Data/*.rxdata|.rvdata|.rvdata2 files were found."
                )
            }
            throw NativeLocalizationError.noTranslatableTextFound
        }

        let sortedFiles = dataFiles.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        var sections: [LocalizationSection] = []
        var glossary: [LocalizationGlossaryEntry] = []
        var glossarySeen: Set<String> = []
        var counter = 0

        func nextID(_ prefix: String) -> String {
            counter += 1
            return String(format: "%@_%04d", prefix, counter)
        }

        func addGlossary(_ source: String, category: String) {
            let trimmed = source.trimmingCharacters(in: .whitespacesAndNewlines)
            guard glossary.count < 80, ScriptTextLoader.isMeaningful(trimmed), glossarySeen.insert(trimmed).inserted else { return }
            glossary.append(LocalizationGlossaryEntry(id: "g_\(glossary.count + 1)", source: trimmed, category: category))
        }

        func relPath(_ url: URL) -> String {
            let rootPath = rootURL.standardizedFileURL.path
            let filePath = url.standardizedFileURL.path
            if filePath.hasPrefix(rootPath + "/") {
                return String(filePath.dropFirst(rootPath.count + 1))
            }
            return url.lastPathComponent
        }

        // First read MapInfos for readable map section titles & glossary
        var mapNames: [Int: String] = [:]
        if let mapInfosURL = sortedFiles.first(where: { $0.deletingPathExtension().lastPathComponent.lowercased() == "mapinfos" }),
           let data = try? Data(contentsOf: mapInfosURL),
           let doc = try? RubyMarshalCodec.decode(data),
           case .hash(let pairs) = doc.root {
            for (k, v) in pairs {
                guard case .fixnum(let id) = k else { continue }
                for iv in doc.ivars(of: v) where iv.name == "@name" {
                    if let s = decodeDirectString(doc: doc, node: iv.value), ScriptTextLoader.isMeaningful(s) {
                        mapNames[Int(id)] = s
                        addGlossary(s, category: "地图")
                    }
                }
            }
        }

        let dbFieldMap: [String: (section: String, fields: Set<String>, glossaryCategory: String?)] = [
            "actors": ("Actors", ["@name", "@nickname", "@description"], "角色"),
            "classes": ("Classes", ["@name"], "职业"),
            "skills": ("Skills", ["@name", "@description", "@message1", "@message2"], "技能"),
            "items": ("Items", ["@name", "@description"], "道具"),
            "weapons": ("Weapons", ["@name", "@description"], "武器"),
            "armors": ("Armors", ["@name", "@description"], "防具"),
            "enemies": ("Enemies", ["@name"], "敌人"),
            "states": ("States", ["@name", "@message1", "@message2", "@message3", "@message4"], nil)
        ]

        for url in sortedFiles {
            let baseLower = url.deletingPathExtension().lastPathComponent.lowercased()
            guard let data = try? Data(contentsOf: url),
                  let doc = try? RubyMarshalCodec.decode(data) else { continue }
            let rel = relPath(url)

            if baseLower == "system" {
                var segs: [LocalizationSegment] = []
                let strFields: Set<String> = ["@game_title", "@currency_unit"]
                let arrFields: Set<String> = ["@elements", "@skill_types", "@weapon_types", "@armor_types"]
                for iv in doc.ivars(of: doc.root) {
                    if strFields.contains(iv.name), let s = decodeDirectString(doc: doc, node: iv.value), ScriptTextLoader.isMeaningful(s) {
                        segs.append(LocalizationSegment(
                            id: nextID("RSYS"),
                            sectionID: "system",
                            sourceText: s,
                            controlTokens: LocalizationControlTokenExtractor.extractTokens(from: s, adapter: .rpgMakerRGSS),
                            locator: .rubyMarshal(relativePath: rel, nodePaths: [[iv.index]])
                        ))
                    } else if arrFields.contains(iv.name), case .array(let items) = iv.value {
                        for (idx, item) in items.enumerated() {
                            if let s = decodeDirectString(doc: doc, node: item), ScriptTextLoader.isMeaningful(s) {
                                segs.append(LocalizationSegment(
                                    id: nextID("RSYS"),
                                    sectionID: "system",
                                    sourceText: s,
                                    controlTokens: LocalizationControlTokenExtractor.extractTokens(from: s, adapter: .rpgMakerRGSS),
                                    locator: .rubyMarshal(relativePath: rel, nodePaths: [[iv.index, idx]])
                                ))
                            }
                        }
                    } else if iv.name == "@terms" {
                        extractTerms(doc: doc, termsNode: iv.value, basePath: [iv.index], rel: rel, nextID: nextID, out: &segs)
                    }
                }
                if !segs.isEmpty {
                    sections.append(LocalizationSection(id: "system", title: "System & Terms", segments: segs))
                }
            } else if let cfg = dbFieldMap[baseLower], case .array(let items) = doc.root {
                var segs: [LocalizationSegment] = []
                for (itemIdx, item) in items.enumerated() {
                    for iv in doc.ivars(of: item) where cfg.fields.contains(iv.name) {
                        // Never touch @note so plugin notetags remain intact.
                        if let s = decodeDirectString(doc: doc, node: iv.value), ScriptTextLoader.isMeaningful(s) {
                            if iv.name == "@name", let cat = cfg.glossaryCategory {
                                addGlossary(s, category: cat)
                            }
                            segs.append(LocalizationSegment(
                                id: nextID("RDB"),
                                sectionID: baseLower,
                                sourceText: s,
                                controlTokens: LocalizationControlTokenExtractor.extractTokens(from: s, adapter: .rpgMakerRGSS),
                                locator: .rubyMarshal(relativePath: rel, nodePaths: [[itemIdx, iv.index]])
                            ))
                        }
                    }
                }
                if !segs.isEmpty {
                    sections.append(LocalizationSection(id: baseLower, title: cfg.section, segments: segs))
                }
            } else if baseLower == "commonevents", case .array(let items) = doc.root {
                var segs: [LocalizationSegment] = []
                for (idx, item) in items.enumerated() {
                    for iv in doc.ivars(of: item) where iv.name == "@list" {
                        extractEventList(doc: doc, listNode: iv.value, listPath: [idx, iv.index], rel: rel, sectionID: "common_events", prefix: "RCE", nextID: nextID, out: &segs)
                    }
                }
                if !segs.isEmpty {
                    sections.append(LocalizationSection(id: "common_events", title: "Common Events", segments: segs))
                }
            } else if baseLower.hasPrefix("map"), baseLower != "mapinfos" {
                let numStr = baseLower.replacingOccurrences(of: "map", with: "")
                let mapID = Int(numStr) ?? 0
                let title = mapNames[mapID].map { "Map \(numStr) · \($0)" } ?? "Map \(numStr)"
                let sectionID = "map_\(numStr)"
                var segs: [LocalizationSegment] = []
                for iv in doc.ivars(of: doc.root) {
                    if iv.name == "@display_name", let s = decodeDirectString(doc: doc, node: iv.value), ScriptTextLoader.isMeaningful(s) {
                        segs.append(LocalizationSegment(
                            id: nextID("RM\(numStr)"),
                            sectionID: sectionID,
                            sourceText: s,
                            controlTokens: LocalizationControlTokenExtractor.extractTokens(from: s, adapter: .rpgMakerRGSS),
                            locator: .rubyMarshal(relativePath: rel, nodePaths: [[iv.index]])
                        ))
                    } else if iv.name == "@events", case .hash(let eventPairs) = iv.value {
                        for (pairIdx, pair) in eventPairs.enumerated() {
                            let eventNodeIdx = pairIdx * 2 + 1
                            for evIV in doc.ivars(of: pair.1) where evIV.name == "@pages" {
                                guard case .array(let pages) = evIV.value else { continue }
                                for (pageIdx, page) in pages.enumerated() {
                                    for pIV in doc.ivars(of: page) where pIV.name == "@list" {
                                        extractEventList(
                                            doc: doc,
                                            listNode: pIV.value,
                                            listPath: [iv.index, eventNodeIdx, evIV.index, pageIdx, pIV.index],
                                            rel: rel,
                                            sectionID: sectionID,
                                            prefix: "RM\(numStr)",
                                            nextID: nextID,
                                            out: &segs
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
                if !segs.isEmpty {
                    sections.append(LocalizationSection(id: sectionID, title: title, segments: segs))
                }
            }
        }

        return LocalizationPackage(
            gameID: game.id,
            gameTitle: game.displayTitle,
            engine: game.engine,
            adapter: .rpgMakerRGSS,
            targetLanguage: targetLanguage,
            glossary: glossary,
            sections: sections,
            warnings: detectEncryptedArchive(rootURL: rootURL).map {
                [L10n.t("检测到加密封包 \($0)，已仅提取外部 Data/ 明文文件。", "Detected archive \($0); extracted only unpacked Data/ files.", .zhHans)]
            } ?? []
        )
    }

    private static func extractTerms(
        doc: RubyMarshalDocument,
        termsNode: RubyMarshalNode,
        basePath: [Int],
        rel: String,
        nextID: (String) -> String,
        out: inout [LocalizationSegment]
    ) {
        for iv in doc.ivars(of: termsNode) {
            if let s = decodeDirectString(doc: doc, node: iv.value), ScriptTextLoader.isMeaningful(s) {
                out.append(LocalizationSegment(
                    id: nextID("RSYS"),
                    sectionID: "system",
                    sourceText: s,
                    controlTokens: LocalizationControlTokenExtractor.extractTokens(from: s, adapter: .rpgMakerRGSS),
                    locator: .rubyMarshal(relativePath: rel, nodePaths: [basePath + [iv.index]])
                ))
            } else if case .array(let arr) = iv.value {
                for (i, item) in arr.enumerated() {
                    if let s = decodeDirectString(doc: doc, node: item), ScriptTextLoader.isMeaningful(s) {
                        out.append(LocalizationSegment(
                            id: nextID("RSYS"),
                            sectionID: "system",
                            sourceText: s,
                            controlTokens: LocalizationControlTokenExtractor.extractTokens(from: s, adapter: .rpgMakerRGSS),
                            locator: .rubyMarshal(relativePath: rel, nodePaths: [basePath + [iv.index, i]])
                        ))
                    }
                }
            }
        }
    }

    private static func extractEventList(
        doc: RubyMarshalDocument,
        listNode: RubyMarshalNode,
        listPath: [Int],
        rel: String,
        sectionID: String,
        prefix: String,
        nextID: (String) -> String,
        out: inout [LocalizationSegment]
    ) {
        guard case .array(let commands) = listNode else { return }
        var i = 0

        func commandCode(_ cmd: RubyMarshalNode) -> Int64? {
            for iv in doc.ivars(of: cmd) where iv.name == "@code" {
                if case .fixnum(let c) = iv.value { return c }
            }
            return nil
        }

        func commandParams(_ cmd: RubyMarshalNode) -> (ivIndex: Int, items: [RubyMarshalNode])? {
            for iv in doc.ivars(of: cmd) where iv.name == "@parameters" {
                if case .array(let arr) = iv.value { return (iv.index, arr) }
            }
            return nil
        }

        while i < commands.count {
            let cmd = commands[i]
            let code = commandCode(cmd) ?? 0
            if code == 401 || code == 405 {
                let targetCode = code
                var paths: [[Int]] = []
                var lines: [String] = []
                while i < commands.count && commandCode(commands[i]) == targetCode {
                    if let params = commandParams(commands[i]), !params.items.isEmpty,
                       let line = decodeDirectString(doc: doc, node: params.items[0]) {
                        paths.append(listPath + [i, params.ivIndex, 0])
                        lines.append(line)
                    }
                    i += 1
                }
                let joined = lines.joined(separator: "\n")
                if !paths.isEmpty && ScriptTextLoader.isMeaningful(joined) {
                    out.append(LocalizationSegment(
                        id: nextID(prefix),
                        sectionID: sectionID,
                        sourceText: joined,
                        controlTokens: LocalizationControlTokenExtractor.extractTokens(from: joined, adapter: .rpgMakerRGSS),
                        locator: .rubyMarshal(relativePath: rel, nodePaths: paths)
                    ))
                }
                continue
            }

            if code == 102, let params = commandParams(commands[i]), !params.items.isEmpty,
               case .array(let choices) = params.items[0] {
                for (cIdx, choiceNode) in choices.enumerated() {
                    if let choice = decodeDirectString(doc: doc, node: choiceNode), ScriptTextLoader.isMeaningful(choice) {
                        out.append(LocalizationSegment(
                            id: nextID(prefix),
                            sectionID: sectionID,
                            sourceText: choice,
                            controlTokens: LocalizationControlTokenExtractor.extractTokens(from: choice, adapter: .rpgMakerRGSS),
                            locator: .rubyMarshal(relativePath: rel, nodePaths: [listPath + [i, params.ivIndex, 0, cIdx]])
                        ))
                    }
                }
            }
            i += 1
        }
    }

    private static func decodeDirectString(doc: RubyMarshalDocument, node: RubyMarshalNode) -> String? {
        switch node {
        case .ivar(let inner, let ivars):
            guard case .rawString(let data) = inner else { return nil }
            let utf8Flag = ivars.contains { pair in
                if doc.symbolName(of: pair.0) == "E", case .bool(true) = pair.1 { return true }
                return false
            }
            if utf8Flag, let s = String(data: data, encoding: .utf8) { return s }
            if let s = String(data: data, encoding: .utf8) { return s }
            let sjis = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.shiftJIS.rawValue)))
            if let s = String(data: data, encoding: sjis) { return s }
            let gbk = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)))
            if let s = String(data: data, encoding: gbk) { return s }
            return String(data: data, encoding: .windowsCP1252)
        case .rawString(let data):
            if let s = String(data: data, encoding: .utf8) { return s }
            let sjis = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.shiftJIS.rawValue)))
            if let s = String(data: data, encoding: sjis) { return s }
            let gbk = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)))
            return String(data: data, encoding: gbk) ?? String(data: data, encoding: .windowsCP1252)
        default:
            return nil
        }
    }

    static func applyPatch(
        package: LocalizationPackage,
        translations: [String: String],
        clonedRootURL: URL
    ) throws -> (applied: Int, files: Int) {
        var editsByFile: [String: [(paths: [[Int]], value: String)]] = [:]
        for seg in package.allSegments {
            guard let translated = translations[seg.id], translated != seg.sourceText else { continue }
            if case .rubyMarshal(let rel, let nodePaths) = seg.locator, !nodePaths.isEmpty {
                editsByFile[rel, default: []].append((nodePaths, translated))
            }
        }

        var applied = 0
        var patchedFiles = 0
        for (rel, edits) in editsByFile {
            let fileURL = clonedRootURL.appendingPathComponent(rel)
            guard let data = try? Data(contentsOf: fileURL),
                  let doc = try? RubyMarshalCodec.decode(data) else { continue }
            var changed = false
            for edit in edits {
                if edit.paths.count == 1 {
                    if doc.setStringValue(edit.value, at: edit.paths[0]) {
                        applied += 1
                        changed = true
                    }
                } else {
                    let lines = edit.value.components(separatedBy: "\n")
                    var anyOK = false
                    for (offset, p) in edit.paths.enumerated() {
                        let chunk: String
                        if offset < edit.paths.count - 1 {
                            chunk = offset < lines.count ? lines[offset] : ""
                        } else {
                            chunk = offset < lines.count ? lines[offset...].joined(separator: "\n") : ""
                        }
                        if doc.setStringValue(chunk, at: p) {
                            anyOK = true
                        }
                    }
                    if anyOK {
                        applied += 1
                        changed = true
                    }
                }
            }
            if changed {
                let encoded = RubyMarshalCodec.encode(doc)
                try encoded.write(to: fileURL, options: .atomic)
                patchedFiles += 1
            }
        }
        return (applied, patchedFiles)
    }
}
