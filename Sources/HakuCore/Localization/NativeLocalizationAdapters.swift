import Foundation

// MARK: - Orchestrator

public struct NativeLocalizationEngine: Sendable {
    public init() {}

    public func preferredAdapter(for engine: GameEngine) -> LocalizationAdapterKind {
        switch engine {
        case .rpgMakerMV, .rpgMakerMZ:
            return .rpgMakerMVMZ
        case .rpgMakerRGSS:
            return .rpgMakerRGSS
        case .rpgMaker2k:
            return .easyRPG
        case .kirikiri:
            return .kirikiri
        case .renpy:
            return .renpy
        case .tyrano:
            return .tyranoScript
        case .onscripter:
            return .onscripter
        case .html5:
            return .html5JSON
        case .flash, .windowsNative:
            return .unsupported
        }
    }

    public func inspect(game: GameEntry) throws -> LocalizationSupportReport {
        let adapter = preferredAdapter(for: game.engine)
        guard adapter != .unsupported else {
            let err: NativeLocalizationError
            if let tech = Self.detectCompiledTechnology(at: game.rootURL, engine: game.engine) {
                err = .compiledBinaryEngine(engine: game.engine, detectedTech: tech)
            } else {
                err = .unsupportedEngine(game.engine)
            }
            return LocalizationSupportReport(
                adapter: .unsupported,
                isSupported: false,
                detectedFiles: [],
                estimatedSegments: 0,
                detectedControlTokens: [],
                warnings: [err.localizedMessage(.zhHans)]
            )
        }
        let pkg = try extractPackage(for: game, targetLanguage: .zhHans)
        let files = uniqueRelativeFiles(in: pkg)
        return LocalizationSupportReport(
            adapter: adapter,
            isSupported: pkg.totalSegmentCount > 0,
            detectedFiles: files,
            estimatedSegments: pkg.totalSegmentCount,
            detectedControlTokens: Array(pkg.allControlTokens.prefix(40)),
            warnings: pkg.warnings
        )
    }

    public func extractPackage(
        for game: GameEntry,
        targetLanguage: TranslationLanguageCode
    ) throws -> LocalizationPackage {
        let rootURL = game.rootURL
        guard FileManager.default.fileExists(atPath: rootURL.path) else {
            throw NativeLocalizationError.invalidSourceDirectory(rootURL.path)
        }
        let adapter = preferredAdapter(for: game.engine)
        switch adapter {
        case .rpgMakerMVMZ:
            return try RPGMakerMVMZAdapter.extract(game: game, rootURL: rootURL, targetLanguage: targetLanguage)
        case .rpgMakerRGSS:
            return try RPGMakerRGSSAdapter.extract(game: game, rootURL: rootURL, targetLanguage: targetLanguage)
        case .easyRPG:
            return try EasyRPGAdapter.extract(game: game, rootURL: rootURL, targetLanguage: targetLanguage)
        case .kirikiri:
            return try KiriKiriAdapter.extract(game: game, rootURL: rootURL, targetLanguage: targetLanguage)
        case .renpy:
            return try RenPyAdapter.extract(game: game, rootURL: rootURL, targetLanguage: targetLanguage)
        case .tyranoScript:
            return try TyranoScriptAdapter.extract(game: game, rootURL: rootURL, targetLanguage: targetLanguage)
        case .onscripter:
            return try ONScripterAdapter.extract(game: game, rootURL: rootURL, targetLanguage: targetLanguage)
        case .html5JSON:
            return try HTML5LocaleAdapter.extract(game: game, rootURL: rootURL, targetLanguage: targetLanguage)
        case .unsupported:
            if let tech = Self.detectCompiledTechnology(at: rootURL, engine: game.engine) {
                throw NativeLocalizationError.compiledBinaryEngine(engine: game.engine, detectedTech: tech)
            }
            throw NativeLocalizationError.unsupportedEngine(game.engine)
        }
    }

    static func detectCompiledTechnology(at rootURL: URL, engine: GameEngine) -> String? {
        if engine == .flash { return "Adobe Flash (.swf)" }
        let fm = FileManager.default
        let items = (try? fm.contentsOfDirectory(at: rootURL, includingPropertiesForKeys: nil))?.map { $0.lastPathComponent.lowercased() } ?? []
        if items.contains("unityplayer.dll") || items.contains(where: { $0.hasSuffix("_data") }) {
            return "Unity Engine"
        }
        if items.contains("data.wolf") || items.contains(where: { $0.hasSuffix(".wolf") }) {
            return "Wolf RPG Editor"
        }
        if items.contains("scene.pck") || items.contains("siglusengine.exe") {
            return "SiglusEngine"
        }
        if items.contains(where: { $0.hasSuffix(".pak") }) || fm.fileExists(atPath: rootURL.appendingPathComponent("Engine").path) {
            return "Unreal Engine"
        }
        if items.contains(where: { $0.hasSuffix(".arc") }) {
            return "BGI / Ethornell"
        }
        return nil
    }

    /// Creates a non-destructive clone (APFS CoW when available) and applies validated translations ONLY inside the clone.
    public func cloneAndApply(
        package: LocalizationPackage,
        validation: LocalizationImportValidation,
        sourceGame: GameEntry,
        destinationRootURL: URL
    ) throws -> LocalizationCloneResult {
        let fm = FileManager.default
        let sourceURL = sourceGame.rootURL
        guard fm.fileExists(atPath: sourceURL.path) else {
            throw NativeLocalizationError.invalidSourceDirectory(sourceURL.path)
        }
        try fm.createDirectory(at: destinationRootURL, withIntermediateDirectories: true)

        let baseName = "\(NativeLocalizationMarkdownCodec.safeFileNameComponent(sourceGame.displayTitle)) [\(package.targetLanguage.shortLabel(.en))]"
        var destURL = destinationRootURL.appendingPathComponent(baseName, isDirectory: true)
        var suffix = 2
        while fm.fileExists(atPath: destURL.path) {
            destURL = destinationRootURL.appendingPathComponent("\(baseName)-\(suffix)", isDirectory: true)
            suffix += 1
        }

        let usedCoW = cloneDirectoryNonDestructively(from: sourceURL, to: destURL)
        if !fm.fileExists(atPath: destURL.path) {
            throw NativeLocalizationError.cloneFailed("Destination directory could not be created.")
        }

        let patchResult: (applied: Int, files: Int)
        switch package.adapter {
        case .rpgMakerMVMZ:
            patchResult = try RPGMakerMVMZAdapter.applyPatch(package: package, translations: validation.translationsByID, clonedRootURL: destURL)
        case .rpgMakerRGSS:
            patchResult = try RPGMakerRGSSAdapter.applyPatch(package: package, translations: validation.translationsByID, clonedRootURL: destURL)
        case .easyRPG:
            patchResult = try EasyRPGAdapter.applyPatch(package: package, translations: validation.translationsByID, clonedRootURL: destURL)
        case .kirikiri:
            patchResult = try KiriKiriAdapter.applyPatch(package: package, translations: validation.translationsByID, clonedRootURL: destURL)
        case .renpy:
            patchResult = try LineReplaceAdapter.applyPatch(package: package, translations: validation.translationsByID, clonedRootURL: destURL, escapeQuotes: true)
        case .tyranoScript:
            patchResult = try LineReplaceAdapter.applyPatch(package: package, translations: validation.translationsByID, clonedRootURL: destURL, escapeQuotes: false)
        case .onscripter:
            patchResult = try LineReplaceAdapter.applyPatch(package: package, translations: validation.translationsByID, clonedRootURL: destURL, escapeQuotes: false)
        case .html5JSON:
            patchResult = try HTML5LocaleAdapter.applyPatch(package: package, translations: validation.translationsByID, clonedRootURL: destURL)
        case .unsupported:
            throw NativeLocalizationError.unsupportedEngine(sourceGame.engine)
        }

        struct CloneMeta: Codable {
            let sourceGameID: UUID
            let sourceGameTitle: String
            let packageID: UUID
            let adapter: String
            let targetLanguage: String
            let appliedSegments: Int
            let patchedFiles: Int
            let createdAt: Date
        }
        let meta = CloneMeta(
            sourceGameID: sourceGame.id,
            sourceGameTitle: sourceGame.displayTitle,
            packageID: package.packageID,
            adapter: package.adapter.rawValue,
            targetLanguage: package.targetLanguage.rawValue,
            appliedSegments: patchResult.applied,
            patchedFiles: patchResult.files,
            createdAt: Date()
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let metaData = try? encoder.encode(meta) {
            try? metaData.write(to: destURL.appendingPathComponent(".playfolio_translation_meta.json"), options: .atomic)
        }

        return LocalizationCloneResult(
            clonedGameURL: destURL,
            appliedSegmentsCount: patchResult.applied,
            patchedFilesCount: patchResult.files,
            usedAPFSCoW: usedCoW
        )
    }

    private func cloneDirectoryNonDestructively(from source: URL, to destination: URL) -> Bool {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/cp")
        proc.arguments = ["-c", "-R", source.path, destination.path]
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        do {
            try proc.run()
            proc.waitUntilExit()
            if proc.terminationStatus == 0 {
                return true
            }
        } catch {}

        try? FileManager.default.removeItem(at: destination)
        do {
            try FileManager.default.copyItem(at: source, to: destination)
            return false
        } catch {
            return false
        }
    }

    private func uniqueRelativeFiles(in package: LocalizationPackage) -> [String] {
        var seen: Set<String> = []
        var files: [String] = []
        for seg in package.allSegments {
            let rel: String
            switch seg.locator {
            case .rpgMakerJSON(let path, _, _): rel = path
            case .rubyMarshal(let path, _): rel = path
            case .easyRPGPO(let poFileName, _, _): rel = "Language/\(poFileName)"
            case .xp3EntryLineReplace(let arc, let internalPath, _, _, _): rel = "\(arc)::\(internalPath)"
            case .lineReplace(let path, _, _, _): rel = path
            case .jsonKeyPath(let path, _): rel = path
            }
            if seen.insert(rel).inserted {
                files.append(rel)
            }
        }
        return files
    }
}

// MARK: - Shared Text Encoding Helper

enum ScriptTextLoader {
    static func decodeBytes(_ data: Data) -> String? {
        if data.count >= 2 && data[0] == 0xFF && data[1] == 0xFE {
            return String(data: data.dropFirst(2), encoding: .utf16LittleEndian)
        }
        if data.count >= 2 && data[0] == 0xFE && data[1] == 0xFF {
            return String(data: data.dropFirst(2), encoding: .utf16BigEndian)
        }
        if let utf8 = String(data: data, encoding: .utf8) {
            return utf8
        }
        let sjis = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.shiftJIS.rawValue)))
        if let s = String(data: data, encoding: sjis) {
            return s
        }
        let gbk = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)))
        return String(data: data, encoding: gbk)
    }

    static func load(url: URL) -> (text: String, encoding: String.Encoding)? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        if data.count >= 2 && data[0] == 0xFF && data[1] == 0xFE,
           let s = String(data: data.dropFirst(2), encoding: .utf16LittleEndian) {
            return (s, .utf16LittleEndian)
        }
        if data.count >= 2 && data[0] == 0xFE && data[1] == 0xFF,
           let s = String(data: data.dropFirst(2), encoding: .utf16BigEndian) {
            return (s, .utf16BigEndian)
        }
        if let utf8 = String(data: data, encoding: .utf8) {
            return (utf8, .utf8)
        }
        let sjis = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.shiftJIS.rawValue)))
        if let s = String(data: data, encoding: sjis) {
            return (s, sjis)
        }
        let gbk = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)))
        if let s = String(data: data, encoding: gbk) {
            return (s, gbk)
        }
        return nil
    }

    static func relativePath(of fileURL: URL, from rootURL: URL) -> String {
        let rootPath = rootURL.standardizedFileURL.path
        let filePath = fileURL.standardizedFileURL.path
        if filePath.hasPrefix(rootPath + "/") {
            return String(filePath.dropFirst(rootPath.count + 1))
        }
        return fileURL.lastPathComponent
    }

    static func enumerateFiles(under rootURL: URL, extensions: Set<String>, skippingDirNames: Set<String> = []) -> [URL] {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: rootURL,
            includingPropertiesForKeys: [.isRegularFileKey, .isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }

        var results: [URL] = []
        while let url = enumerator.nextObject() as? URL {
            let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .isDirectoryKey])
            if values?.isDirectory == true {
                if skippingDirNames.contains(url.lastPathComponent.lowercased()) {
                    enumerator.skipDescendants()
                }
                continue
            }
            if values?.isRegularFile == true && extensions.contains(url.pathExtension.lowercased()) {
                results.append(url)
            }
        }
        return results.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }

    static func isMeaningful(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        return trimmed.unicodeScalars.contains { CharacterSet.letters.contains($0) }
    }
}

// MARK: - Adapter 1: RPG Maker MV / MZ

private enum RPGMakerMVMZAdapter {
    static func locateDataDirectory(rootURL: URL) -> URL? {
        let fm = FileManager.default
        let wwwData = rootURL.appendingPathComponent("www/data", isDirectory: true)
        if fm.fileExists(atPath: wwwData.path) { return wwwData }
        let rootData = rootURL.appendingPathComponent("data", isDirectory: true)
        if fm.fileExists(atPath: rootData.path) { return rootData }
        return nil
    }

    static func extract(game: GameEntry, rootURL: URL, targetLanguage: TranslationLanguageCode) throws -> LocalizationPackage {
        guard let dataDir = locateDataDirectory(rootURL: rootURL) else {
            return try HTML5LocaleAdapter.extract(game: game, rootURL: rootURL, targetLanguage: targetLanguage, adapterOverride: .rpgMakerMVMZ)
        }

        let fm = FileManager.default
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

        // 1. System.json
        let systemURL = dataDir.appendingPathComponent("System.json")
        if let sysData = try? Data(contentsOf: systemURL),
           let sysObj = try? JSONSerialization.jsonObject(with: sysData) as? [String: Any] {
            let rel = ScriptTextLoader.relativePath(of: systemURL, from: rootURL)
            var segs: [LocalizationSegment] = []
            for key in ["gameTitle", "currencyUnit"] {
                if let val = sysObj[key] as? String, ScriptTextLoader.isMeaningful(val) {
                    segs.append(LocalizationSegment(
                        id: nextID("SYS"),
                        sectionID: "system",
                        sourceText: val,
                        controlTokens: LocalizationControlTokenExtractor.extractTokens(from: val, adapter: .rpgMakerMVMZ),
                        locator: .rpgMakerJSON(relativePath: rel, jsonPath: [key], commandIndices: nil)
                    ))
                }
            }
            if let terms = sysObj["terms"] as? [String: Any] {
                for group in ["basic", "commands", "params"] {
                    if let arr = terms[group] as? [Any] {
                        for (idx, item) in arr.enumerated() {
                            if let s = item as? String, ScriptTextLoader.isMeaningful(s) {
                                segs.append(LocalizationSegment(
                                    id: nextID("SYS"),
                                    sectionID: "system",
                                    sourceText: s,
                                    controlTokens: LocalizationControlTokenExtractor.extractTokens(from: s, adapter: .rpgMakerMVMZ),
                                    locator: .rpgMakerJSON(relativePath: rel, jsonPath: ["terms", group, "\(idx)"], commandIndices: nil)
                                ))
                            }
                        }
                    }
                }
                if let messages = terms["messages"] as? [String: Any] {
                    for key in messages.keys.sorted() {
                        if let s = messages[key] as? String, ScriptTextLoader.isMeaningful(s) {
                            segs.append(LocalizationSegment(
                                id: nextID("SYS"),
                                sectionID: "system",
                                sourceText: s,
                                controlTokens: LocalizationControlTokenExtractor.extractTokens(from: s, adapter: .rpgMakerMVMZ),
                                locator: .rpgMakerJSON(relativePath: rel, jsonPath: ["terms", "messages", key], commandIndices: nil)
                            ))
                        }
                    }
                }
            }
            if !segs.isEmpty {
                sections.append(LocalizationSection(id: "system", title: "System & UI", segments: segs))
            }
        }

        // 2. Database files (never touch `note` so plugin notetags stay intact)
        let dbConfigs: [(file: String, section: String, fields: [String], glossaryCategory: String?)] = [
            ("Actors.json", "Actors", ["name", "nickname", "profile"], "角色"),
            ("Classes.json", "Classes", ["name"], "职业"),
            ("Skills.json", "Skills", ["name", "description", "message1", "message2"], "技能"),
            ("Items.json", "Items", ["name", "description"], "道具"),
            ("Weapons.json", "Weapons", ["name", "description"], "武器"),
            ("Armors.json", "Armors", ["name", "description"], "防具"),
            ("Enemies.json", "Enemies", ["name"], "敌人"),
            ("States.json", "States", ["name", "message1", "message2", "message3", "message4"], nil)
        ]

        for cfg in dbConfigs {
            let url = dataDir.appendingPathComponent(cfg.file)
            guard let data = try? Data(contentsOf: url),
                  let arr = try? JSONSerialization.jsonObject(with: data) as? [Any] else { continue }
            let rel = ScriptTextLoader.relativePath(of: url, from: rootURL)
            var segs: [LocalizationSegment] = []
            for (idx, item) in arr.enumerated() {
                guard let dict = item as? [String: Any] else { continue }
                for field in cfg.fields {
                    if let val = dict[field] as? String, ScriptTextLoader.isMeaningful(val) {
                        if field == "name", let cat = cfg.glossaryCategory {
                            addGlossary(val, category: cat)
                        }
                        segs.append(LocalizationSegment(
                            id: nextID("DB"),
                            sectionID: cfg.section.lowercased(),
                            sourceText: val,
                            controlTokens: LocalizationControlTokenExtractor.extractTokens(from: val, adapter: .rpgMakerMVMZ),
                            locator: .rpgMakerJSON(relativePath: rel, jsonPath: ["\(idx)", field], commandIndices: nil)
                        ))
                    }
                }
            }
            if !segs.isEmpty {
                sections.append(LocalizationSection(id: cfg.section.lowercased(), title: cfg.section, segments: segs))
            }
        }

        // 3. MapInfos.json (Map names for Glossary & readable Map section titles)
        var mapNames: [Int: String] = [:]
        let mapInfosURL = dataDir.appendingPathComponent("MapInfos.json")
        if let infoData = try? Data(contentsOf: mapInfosURL),
           let infoArr = try? JSONSerialization.jsonObject(with: infoData) as? [Any] {
            for item in infoArr {
                if let dict = item as? [String: Any],
                   let id = dict["id"] as? Int,
                   let name = dict["name"] as? String {
                    mapNames[id] = name
                    addGlossary(name, category: "地图")
                }
            }
        }

        // 4. MapXXX.json event commands (401 Show Text, 405 Scrolling Text, 102 Show Choices)
        let mapFiles = ((try? fm.contentsOfDirectory(at: dataDir, includingPropertiesForKeys: nil)) ?? [])
            .filter { url in
                let name = url.lastPathComponent
                return name.hasPrefix("Map") && name.hasSuffix(".json") && name != "MapInfos.json"
            }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }

        for mapURL in mapFiles {
            guard let data = try? Data(contentsOf: mapURL),
                  let mapObj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { continue }
            let rel = ScriptTextLoader.relativePath(of: mapURL, from: rootURL)
            let numStr = mapURL.deletingPathExtension().lastPathComponent.replacingOccurrences(of: "Map", with: "")
            let mapID = Int(numStr) ?? 0
            let mapTitle = mapNames[mapID].map { "Map \(numStr) · \($0)" } ?? "Map \(numStr)"
            var segs: [LocalizationSegment] = []

            if let displayName = mapObj["displayName"] as? String, ScriptTextLoader.isMeaningful(displayName) {
                segs.append(LocalizationSegment(
                    id: nextID("M\(numStr)"),
                    sectionID: "map_\(numStr)",
                    sourceText: displayName,
                    controlTokens: LocalizationControlTokenExtractor.extractTokens(from: displayName, adapter: .rpgMakerMVMZ),
                    locator: .rpgMakerJSON(relativePath: rel, jsonPath: ["displayName"], commandIndices: nil)
                ))
            }

            if let events = mapObj["events"] as? [Any] {
                for (evIdx, ev) in events.enumerated() {
                    guard let evObj = ev as? [String: Any],
                          let pages = evObj["pages"] as? [Any] else { continue }
                    for (pageIdx, page) in pages.enumerated() {
                        guard let pageObj = page as? [String: Any],
                              let list = pageObj["list"] as? [[String: Any]] else { continue }
                        segs.append(contentsOf: extractEventCommands(
                            list: list,
                            relPath: rel,
                            basePath: ["events", "\(evIdx)", "pages", "\(pageIdx)", "list"],
                            sectionID: "map_\(numStr)",
                            idPrefix: "M\(numStr)",
                            nextID: nextID
                        ))
                    }
                }
            }
            if !segs.isEmpty {
                sections.append(LocalizationSection(id: "map_\(numStr)", title: mapTitle, segments: segs))
            }
        }

        // 5. CommonEvents.json
        let commonURL = dataDir.appendingPathComponent("CommonEvents.json")
        if let ceData = try? Data(contentsOf: commonURL),
           let ceArr = try? JSONSerialization.jsonObject(with: ceData) as? [Any] {
            let rel = ScriptTextLoader.relativePath(of: commonURL, from: rootURL)
            var segs: [LocalizationSegment] = []
            for (idx, ce) in ceArr.enumerated() {
                guard let ceObj = ce as? [String: Any],
                      let list = ceObj["list"] as? [[String: Any]] else { continue }
                segs.append(contentsOf: extractEventCommands(
                    list: list,
                    relPath: rel,
                    basePath: ["\(idx)", "list"],
                    sectionID: "common_events",
                    idPrefix: "CE",
                    nextID: nextID
                ))
            }
            if !segs.isEmpty {
                sections.append(LocalizationSection(id: "common_events", title: "Common Events", segments: segs))
            }
        }

        // 6. Demo / MTool fallback: include root ManualTransFile.json if present (e.g. Playfolio Demo RPG)
        let manualURL = rootURL.appendingPathComponent("ManualTransFile.json")
        if let mData = try? Data(contentsOf: manualURL),
           let mDict = try? JSONSerialization.jsonObject(with: mData) as? [String: Any] {
            let rel = ScriptTextLoader.relativePath(of: manualURL, from: rootURL)
            var segs: [LocalizationSegment] = []
            for key in mDict.keys.sorted() {
                if let val = mDict[key] as? String, ScriptTextLoader.isMeaningful(key) {
                    segs.append(LocalizationSegment(
                        id: nextID("DICT"),
                        sectionID: "mtool_dict",
                        sourceText: key,
                        controlTokens: LocalizationControlTokenExtractor.extractTokens(from: key, adapter: .rpgMakerMVMZ),
                        locator: .jsonKeyPath(relativePath: rel, keyPath: [key])
                    ))
                    _ = val
                }
            }
            if !segs.isEmpty {
                sections.append(LocalizationSection(id: "mtool_dict", title: "ManualTransFile.json", segments: segs))
            }
        }

        return LocalizationPackage(
            gameID: game.id,
            gameTitle: game.displayTitle,
            engine: game.engine,
            adapter: .rpgMakerMVMZ,
            targetLanguage: targetLanguage,
            glossary: glossary,
            sections: sections
        )
    }

    private static func extractEventCommands(
        list: [[String: Any]],
        relPath: String,
        basePath: [String],
        sectionID: String,
        idPrefix: String,
        nextID: (String) -> String
    ) -> [LocalizationSegment] {
        var result: [LocalizationSegment] = []
        var currentSpeaker: String?
        var i = 0

        while i < list.count {
            let cmd = list[i]
            let code = cmd["code"] as? Int ?? 0
            let params = cmd["parameters"] as? [Any] ?? []

            if code == 101 {
                // RPG Maker MZ stores speaker name in parameters[4]
                if params.count >= 5, let sp = params[4] as? String, !sp.trimmingCharacters(in: .whitespaces).isEmpty {
                    currentSpeaker = sp
                } else {
                    currentSpeaker = nil
                }
                i += 1
                continue
            }

            if code == 401 || code == 405 {
                let targetCode = code
                var indices: [Int] = []
                var lines: [String] = []
                while i < list.count, (list[i]["code"] as? Int) == targetCode {
                    let p = list[i]["parameters"] as? [Any] ?? []
                    if let line = p.first as? String {
                        indices.append(i)
                        lines.append(line)
                    }
                    i += 1
                }
                let joined = lines.joined(separator: "\n")
                if ScriptTextLoader.isMeaningful(joined) {
                    result.append(LocalizationSegment(
                        id: nextID(idPrefix),
                        sectionID: sectionID,
                        speaker: targetCode == 401 ? currentSpeaker : nil,
                        sourceText: joined,
                        controlTokens: LocalizationControlTokenExtractor.extractTokens(from: joined, adapter: .rpgMakerMVMZ),
                        locator: .rpgMakerJSON(relativePath: relPath, jsonPath: basePath, commandIndices: indices)
                    ))
                }
                continue
            }

            if code == 102, let choices = params.first as? [String] {
                for (cIdx, choice) in choices.enumerated() where ScriptTextLoader.isMeaningful(choice) {
                    result.append(LocalizationSegment(
                        id: nextID(idPrefix),
                        sectionID: sectionID,
                        speaker: nil,
                        sourceText: choice,
                        controlTokens: LocalizationControlTokenExtractor.extractTokens(from: choice, adapter: .rpgMakerMVMZ),
                        locator: .rpgMakerJSON(relativePath: relPath, jsonPath: basePath + ["\(i)", "parameters", "0", "\(cIdx)"], commandIndices: nil)
                    ))
                }
            }
            i += 1
        }
        return result
    }

    static func applyPatch(
        package: LocalizationPackage,
        translations: [String: String],
        clonedRootURL: URL
    ) throws -> (applied: Int, files: Int) {
        var jsonEditsByFile: [String: [(path: [String], commandIndices: [Int]?, value: String)]] = [:]
        var dictEditsByFile: [String: [([String], String)]] = [:]

        for seg in package.allSegments {
            guard let translated = translations[seg.id], translated != seg.sourceText else { continue }
            switch seg.locator {
            case .rpgMakerJSON(let rel, let path, let cmdIndices):
                jsonEditsByFile[rel, default: []].append((path, cmdIndices, translated))
            case .jsonKeyPath(let rel, let keyPath):
                dictEditsByFile[rel, default: []].append((keyPath, translated))
            case .lineReplace, .rubyMarshal, .easyRPGPO, .xp3EntryLineReplace:
                break
            }
        }

        var applied = 0
        var patchedFiles: Set<String> = []

        for (rel, edits) in jsonEditsByFile {
            let fileURL = clonedRootURL.appendingPathComponent(rel)
            guard let data = try? Data(contentsOf: fileURL),
                  var rootObj = try? JSONSerialization.jsonObject(with: data, options: [.mutableContainers]) else {
                continue
            }
            var fileChanged = false
            for edit in edits {
                if let indices = edit.commandIndices, !indices.isEmpty {
                    if applyEventCommandPatch(root: &rootObj, listPath: edit.path, indices: indices, translated: edit.value) {
                        applied += 1
                        fileChanged = true
                    }
                } else {
                    if JSONPathPatcher.setString(in: &rootObj, path: edit.path, value: edit.value) {
                        applied += 1
                        fileChanged = true
                    }
                }
            }
            if fileChanged, let outData = try? JSONSerialization.data(withJSONObject: rootObj, options: [.prettyPrinted]) {
                try outData.write(to: fileURL, options: .atomic)
                patchedFiles.insert(rel)
            }
        }

        for (rel, edits) in dictEditsByFile {
            let fileURL = clonedRootURL.appendingPathComponent(rel)
            guard let data = try? Data(contentsOf: fileURL),
                  var rootObj = try? JSONSerialization.jsonObject(with: data, options: [.mutableContainers]) else {
                continue
            }
            var fileChanged = false
            for (kp, value) in edits {
                if JSONPathPatcher.setString(in: &rootObj, path: kp, value: value) {
                    applied += 1
                    fileChanged = true
                }
            }
            if fileChanged, let outData = try? JSONSerialization.data(withJSONObject: rootObj, options: [.prettyPrinted, .sortedKeys]) {
                try outData.write(to: fileURL, options: .atomic)
                patchedFiles.insert(rel)
            }
        }

        return (applied, patchedFiles.count)
    }

    private static func applyEventCommandPatch(
        root: inout Any,
        listPath: [String],
        indices: [Int],
        translated: String
    ) -> Bool {
        guard var list = JSONPathPatcher.getValue(in: root, path: listPath) as? [[String: Any]] else {
            return false
        }
        let lines = translated.components(separatedBy: "\n")
        for (offset, cmdIndex) in indices.enumerated() {
            guard cmdIndex < list.count else { continue }
            var cmd = list[cmdIndex]
            var params = cmd["parameters"] as? [Any] ?? [""]
            if offset < indices.count - 1 {
                params[0] = offset < lines.count ? lines[offset] : ""
            } else {
                // Keep any overflow lines joined onto the last command so no text is ever lost
                let rest = offset < lines.count ? lines[offset...].joined(separator: "\n") : ""
                params[0] = rest
            }
            cmd["parameters"] = params
            list[cmdIndex] = cmd
        }
        return JSONPathPatcher.setValue(in: &root, path: listPath, value: list)
    }
}

// MARK: - Recursive JSON Path Patcher

private enum JSONPathPatcher {
    static func getValue(in root: Any, path: [String]) -> Any? {
        var current: Any = root
        for key in path {
            if let dict = current as? [String: Any] {
                guard let next = dict[key] else { return nil }
                current = next
            } else if let arr = current as? [Any], let idx = Int(key), idx >= 0, idx < arr.count {
                current = arr[idx]
            } else {
                return nil
            }
        }
        return current
    }

    static func setString(in root: inout Any, path: [String], value: String) -> Bool {
        setValue(in: &root, path: path, value: value)
    }

    static func setValue(in root: inout Any, path: [String], value: Any) -> Bool {
        guard let head = path.first else { return false }
        let tail = Array(path.dropFirst())

        if var dict = root as? [String: Any] {
            if tail.isEmpty {
                dict[head] = value
                root = dict
                return true
            }
            guard var child = dict[head] else { return false }
            let ok = setValue(in: &child, path: tail, value: value)
            if ok {
                dict[head] = child
                root = dict
            }
            return ok
        }

        if var arr = root as? [Any], let idx = Int(head), idx >= 0, idx < arr.count {
            if tail.isEmpty {
                arr[idx] = value
                root = arr
                return true
            }
            var child = arr[idx]
            let ok = setValue(in: &child, path: tail, value: value)
            if ok {
                arr[idx] = child
                root = arr
            }
            return ok
        }

        return false
    }
}

// MARK: - Adapter 2: Ren'Py (.rpy)

private enum RenPyAdapter {
    static func extract(game: GameEntry, rootURL: URL, targetLanguage: TranslationLanguageCode) throws -> LocalizationPackage {
        let gameDir = rootURL.appendingPathComponent("game", isDirectory: true)
        let scanRoot = FileManager.default.fileExists(atPath: gameDir.path) ? gameDir : rootURL
        let files = ScriptTextLoader.enumerateFiles(under: scanRoot, extensions: ["rpy"], skippingDirNames: ["tl", "cache"])

        var sections: [LocalizationSection] = []
        var glossary: [LocalizationGlossaryEntry] = []
        var glossarySeen: Set<String> = []
        var counter = 0

        func nextID() -> String {
            counter += 1
            return String(format: "RPY_%04d", counter)
        }

        let charRegex = try? NSRegularExpression(pattern: #"^\s*define\s+([A-Za-z0-9_]+)\s*=\s*Character\(\s*"([^"]+)"#)
        let labelRegex = try? NSRegularExpression(pattern: #"^\s*label\s+([A-Za-z0-9_]+)\s*:"#)
        let configNameRegex = try? NSRegularExpression(pattern: #"^(\s*config\.name\s*=\s*_?\(\s*")([^"]+)("\s*\).*)$"#)
        let dialogueRegex = try? NSRegularExpression(pattern: #"^(\s*(?:([A-Za-z0-9_]+)\s+)?")((?:[^"\\]|\\.)+)("\s*)$"#)

        var speakerNames: [String: String] = [:]
        // Pass 1: discover Character definitions
        for fileURL in files {
            guard let loaded = ScriptTextLoader.load(url: fileURL), let charRegex else { continue }
            for line in loaded.text.components(separatedBy: "\n") {
                let ns = line as NSString
                if let m = charRegex.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) {
                    let varName = ns.substring(with: m.range(at: 1))
                    let displayName = ns.substring(with: m.range(at: 2))
                    speakerNames[varName] = displayName
                    if glossary.count < 80 && glossarySeen.insert(displayName).inserted {
                        glossary.append(LocalizationGlossaryEntry(id: "g_\(glossary.count + 1)", source: displayName, category: "角色"))
                    }
                }
            }
        }

        let reservedPrefixes: Set<String> = ["if", "elif", "else", "return", "jump", "call", "scene", "show", "hide", "play", "stop", "voice", "sound", "define", "default", "transform", "style", "screen", "python", "init", "image", "menu"]

        for fileURL in files {
            guard let loaded = ScriptTextLoader.load(url: fileURL) else { continue }
            let rel = ScriptTextLoader.relativePath(of: fileURL, from: rootURL)
            let lines = loaded.text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
            var currentSection = rel
            var currentSegs: [LocalizationSegment] = []

            func flushSection() {
                if !currentSegs.isEmpty {
                    sections.append(LocalizationSection(id: currentSection, title: currentSection, segments: currentSegs))
                    currentSegs = []
                }
            }

            for (idx, line) in lines.enumerated() {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
                let ns = line as NSString
                let fullRange = NSRange(location: 0, length: ns.length)

                if let m = labelRegex?.firstMatch(in: line, range: fullRange) {
                    flushSection()
                    currentSection = "\(rel) · \(ns.substring(with: m.range(at: 1)))"
                    continue
                }
                if let m = configNameRegex?.firstMatch(in: line, range: fullRange) {
                    let prefix = ns.substring(with: m.range(at: 1))
                    let content = ns.substring(with: m.range(at: 2))
                    let suffix = ns.substring(with: m.range(at: 3))
                    if ScriptTextLoader.isMeaningful(content) {
                        currentSegs.append(LocalizationSegment(
                            id: nextID(),
                            sectionID: currentSection,
                            sourceText: content,
                            controlTokens: LocalizationControlTokenExtractor.extractTokens(from: content, adapter: .renpy),
                            locator: .lineReplace(relativePath: rel, lineIndex: idx, prefix: prefix, suffix: suffix)
                        ))
                    }
                    continue
                }
                if let m = dialogueRegex?.firstMatch(in: line, range: fullRange) {
                    let prefix = ns.substring(with: m.range(at: 1))
                    let speakerVarRange = m.range(at: 2)
                    let speakerVar = speakerVarRange.location != NSNotFound ? ns.substring(with: speakerVarRange) : nil
                    if let speakerVar, reservedPrefixes.contains(speakerVar.lowercased()) {
                        continue
                    }
                    let content = ns.substring(with: m.range(at: 3))
                    let suffix = ns.substring(with: m.range(at: 4))
                    if ScriptTextLoader.isMeaningful(content) {
                        currentSegs.append(LocalizationSegment(
                            id: nextID(),
                            sectionID: currentSection,
                            speaker: speakerVar.flatMap { speakerNames[$0] ?? $0 },
                            sourceText: content,
                            controlTokens: LocalizationControlTokenExtractor.extractTokens(from: content, adapter: .renpy),
                            locator: .lineReplace(relativePath: rel, lineIndex: idx, prefix: prefix, suffix: suffix)
                        ))
                    }
                }
            }
            flushSection()
        }

        return LocalizationPackage(
            gameID: game.id,
            gameTitle: game.displayTitle,
            engine: game.engine,
            adapter: .renpy,
            targetLanguage: targetLanguage,
            glossary: glossary,
            sections: sections
        )
    }
}

// MARK: - Adapter 3: TyranoScript (.ks)

private enum TyranoScriptAdapter {
    static func extract(game: GameEntry, rootURL: URL, targetLanguage: TranslationLanguageCode) throws -> LocalizationPackage {
        let scenarioDir = rootURL.appendingPathComponent("data/scenario", isDirectory: true)
        let scanRoot = FileManager.default.fileExists(atPath: scenarioDir.path) ? scenarioDir : rootURL
        let files = ScriptTextLoader.enumerateFiles(under: scanRoot, extensions: ["ks"])

        var sections: [LocalizationSection] = []
        var counter = 0

        func nextID() -> String {
            counter += 1
            return String(format: "TYR_%04d", counter)
        }

        for fileURL in files {
            guard let loaded = ScriptTextLoader.load(url: fileURL) else { continue }
            let rel = ScriptTextLoader.relativePath(of: fileURL, from: rootURL)
            let lines = loaded.text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
            var currentSection = rel
            var currentSpeaker: String?
            var currentSegs: [LocalizationSegment] = []

            func flushSection() {
                if !currentSegs.isEmpty {
                    sections.append(LocalizationSection(id: currentSection, title: currentSection, segments: currentSegs))
                    currentSegs = []
                }
            }

            for (idx, line) in lines.enumerated() {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.isEmpty || trimmed.hasPrefix(";") || trimmed.hasPrefix("@") { continue }
                if trimmed.hasPrefix("*") {
                    flushSection()
                    currentSection = "\(rel) · \(trimmed)"
                    continue
                }
                if trimmed.hasPrefix("#") {
                    let sp = String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces)
                    currentSpeaker = sp.isEmpty ? nil : sp
                    continue
                }
                // Strip inline [tags] solely to check whether there is actual spoken text
                let stripped = trimmed.replacingOccurrences(of: #"\[[^\]]+\]"#, with: "", options: .regularExpression)
                    .trimmingCharacters(in: .whitespaces)
                guard ScriptTextLoader.isMeaningful(stripped) else { continue }

                let leadingCount = line.prefix(while: { $0 == " " || $0 == "\t" }).count
                let prefix = String(line.prefix(leadingCount))
                let content = String(line.dropFirst(leadingCount))
                currentSegs.append(LocalizationSegment(
                    id: nextID(),
                    sectionID: currentSection,
                    speaker: currentSpeaker,
                    sourceText: content,
                    controlTokens: LocalizationControlTokenExtractor.extractTokens(from: content, adapter: .tyranoScript),
                    locator: .lineReplace(relativePath: rel, lineIndex: idx, prefix: prefix, suffix: "")
                ))
            }
            flushSection()
        }

        return LocalizationPackage(
            gameID: game.id,
            gameTitle: game.displayTitle,
            engine: game.engine,
            adapter: .tyranoScript,
            targetLanguage: targetLanguage,
            glossary: [],
            sections: sections
        )
    }
}

// MARK: - Adapter 4: ONScripter (0.txt / nscript.txt / 00.txt)

private enum ONScripterAdapter {
    static let candidateNames = ["0.txt", "nscript.txt", "00.txt"]

    static func extract(game: GameEntry, rootURL: URL, targetLanguage: TranslationLanguageCode) throws -> LocalizationPackage {
        let fm = FileManager.default
        let scriptURLs = candidateNames
            .map { rootURL.appendingPathComponent($0) }
            .filter { fm.fileExists(atPath: $0.path) }

        var sections: [LocalizationSection] = []
        var counter = 0

        func nextID() -> String {
            counter += 1
            return String(format: "ONS_%04d", counter)
        }

        let commandPrefixes = ["bg ", "ld ", "cl ", "bgm ", "se ", "wave ", "mov ", "add ", "sub ", "if ", "goto ", "gosub ", "return", "end", "wait ", "delay ", "caption ", "def", "game", "reset", "csp", "lsp", "print "]

        for fileURL in scriptURLs {
            guard let loaded = ScriptTextLoader.load(url: fileURL) else { continue }
            let rel = ScriptTextLoader.relativePath(of: fileURL, from: rootURL)
            let lines = loaded.text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
            var currentSection = rel
            var currentSegs: [LocalizationSegment] = []

            func flushSection() {
                if !currentSegs.isEmpty {
                    sections.append(LocalizationSection(id: currentSection, title: currentSection, segments: currentSegs))
                    currentSegs = []
                }
            }

            for (idx, line) in lines.enumerated() {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.isEmpty || trimmed.hasPrefix(";") { continue }
                if trimmed.hasPrefix("*") {
                    flushSection()
                    currentSection = "\(rel) · \(trimmed)"
                    continue
                }
                let lower = trimmed.lowercased()
                if commandPrefixes.contains(where: { lower.hasPrefix($0) }) { continue }

                var suffix = ""
                var body = trimmed
                while let last = body.last, last == "@" || last == "\\" || last == "/" {
                    suffix = String(last) + suffix
                    body.removeLast()
                }
                guard ScriptTextLoader.isMeaningful(body) else { continue }

                let leadingCount = line.prefix(while: { $0 == " " || $0 == "\t" }).count
                let prefix = String(line.prefix(leadingCount))
                currentSegs.append(LocalizationSegment(
                    id: nextID(),
                    sectionID: currentSection,
                    sourceText: body,
                    controlTokens: LocalizationControlTokenExtractor.extractTokens(from: body, adapter: .onscripter),
                    locator: .lineReplace(relativePath: rel, lineIndex: idx, prefix: prefix, suffix: suffix)
                ))
            }
            flushSection()
        }

        return LocalizationPackage(
            gameID: game.id,
            gameTitle: game.displayTitle,
            engine: game.engine,
            adapter: .onscripter,
            targetLanguage: targetLanguage,
            glossary: [],
            sections: sections
        )
    }
}

// MARK: - Adapter 5: HTML5 / Generic JSON Locales

private enum HTML5LocaleAdapter {
    private static let excludedNames: Set<String> = ["package.json", "package-lock.json", "tsconfig.json", "jsconfig.json"]

    static func extract(
        game: GameEntry,
        rootURL: URL,
        targetLanguage: TranslationLanguageCode,
        adapterOverride: LocalizationAdapterKind = .html5JSON
    ) throws -> LocalizationPackage {
        let allJSON = ScriptTextLoader.enumerateFiles(under: rootURL, extensions: ["json"], skippingDirNames: ["node_modules", ".git"])
        let candidates = allJSON.filter { url in
            let name = url.lastPathComponent.lowercased()
            if excludedNames.contains(name) { return false }
            let rel = ScriptTextLoader.relativePath(of: url, from: rootURL).lowercased()
            return name == "manualtransfile.json"
                || rel.contains("locale")
                || rel.contains("lang")
                || rel.contains("i18n")
                || !rel.contains("/")
        }

        var sections: [LocalizationSection] = []
        var counter = 0

        func nextID() -> String {
            counter += 1
            return String(format: "JSON_%04d", counter)
        }

        for url in candidates {
            guard let data = try? Data(contentsOf: url),
                  let obj = try? JSONSerialization.jsonObject(with: data) else { continue }
            let rel = ScriptTextLoader.relativePath(of: url, from: rootURL)
            var segs: [LocalizationSegment] = []
            collectStringLeaves(in: obj, path: [], rel: rel, sectionID: rel, adapter: adapterOverride, nextID: nextID, out: &segs)
            if !segs.isEmpty {
                sections.append(LocalizationSection(id: rel, title: rel, segments: segs))
            }
        }

        return LocalizationPackage(
            gameID: game.id,
            gameTitle: game.displayTitle,
            engine: game.engine,
            adapter: adapterOverride,
            targetLanguage: targetLanguage,
            glossary: [],
            sections: sections
        )
    }

    private static func collectStringLeaves(
        in node: Any,
        path: [String],
        rel: String,
        sectionID: String,
        adapter: LocalizationAdapterKind,
        nextID: () -> String,
        out: inout [LocalizationSegment]
    ) {
        if let dict = node as? [String: Any] {
            for key in dict.keys.sorted() {
                if let child = dict[key] {
                    collectStringLeaves(in: child, path: path + [key], rel: rel, sectionID: sectionID, adapter: adapter, nextID: nextID, out: &out)
                }
            }
        } else if let str = node as? String, !path.isEmpty, ScriptTextLoader.isMeaningful(str) {
            out.append(LocalizationSegment(
                id: nextID(),
                sectionID: sectionID,
                sourceText: str,
                controlTokens: LocalizationControlTokenExtractor.extractTokens(from: str, adapter: adapter),
                locator: .jsonKeyPath(relativePath: rel, keyPath: path)
            ))
        }
    }

    static func applyPatch(
        package: LocalizationPackage,
        translations: [String: String],
        clonedRootURL: URL
    ) throws -> (applied: Int, files: Int) {
        var editsByFile: [String: [([String], String)]] = [:]
        for seg in package.allSegments {
            guard let translated = translations[seg.id], translated != seg.sourceText else { continue }
            if case .jsonKeyPath(let rel, let kp) = seg.locator {
                editsByFile[rel, default: []].append((kp, translated))
            }
        }
        var applied = 0
        var patchedFiles = 0
        for (rel, edits) in editsByFile {
            let fileURL = clonedRootURL.appendingPathComponent(rel)
            guard let data = try? Data(contentsOf: fileURL),
                  var rootObj = try? JSONSerialization.jsonObject(with: data, options: [.mutableContainers]) else { continue }
            var changed = false
            for (kp, val) in edits {
                if JSONPathPatcher.setString(in: &rootObj, path: kp, value: val) {
                    applied += 1
                    changed = true
                }
            }
            if changed, let outData = try? JSONSerialization.data(withJSONObject: rootObj, options: [.prettyPrinted, .sortedKeys]) {
                try outData.write(to: fileURL, options: .atomic)
                patchedFiles += 1
            }
        }
        return (applied, patchedFiles)
    }
}

// MARK: - Shared Line Replace Patcher (Ren'Py / TyranoScript / ONScripter)

enum LineReplaceAdapter {
    static func applyPatch(
        package: LocalizationPackage,
        translations: [String: String],
        clonedRootURL: URL,
        escapeQuotes: Bool,
        forceUTF16LEForKS: Bool = false
    ) throws -> (applied: Int, files: Int) {
        var editsByFile: [String: [(lineIndex: Int, prefix: String, suffix: String, value: String)]] = [:]
        for seg in package.allSegments {
            guard let translated = translations[seg.id], translated != seg.sourceText else { continue }
            if case .lineReplace(let rel, let idx, let prefix, let suffix) = seg.locator {
                editsByFile[rel, default: []].append((idx, prefix, suffix, translated))
            }
        }

        var applied = 0
        var patchedFiles = 0
        for (rel, edits) in editsByFile {
            let fileURL = clonedRootURL.appendingPathComponent(rel)
            guard let loaded = ScriptTextLoader.load(url: fileURL) else { continue }
            let usesCRLF = loaded.text.contains("\r\n")
            var lines = loaded.text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
            var changed = false
            for edit in edits where edit.lineIndex >= 0 && edit.lineIndex < lines.count {
                let sanitized = escapeQuotes
                    ? edit.value.replacingOccurrences(of: "\\\"", with: "\"").replacingOccurrences(of: "\"", with: "\\\"")
                    : edit.value
                let singleLine = sanitized.replacingOccurrences(of: "\n", with: escapeQuotes ? "\\n" : " ")
                lines[edit.lineIndex] = "\(edit.prefix)\(singleLine)\(edit.suffix)"
                applied += 1
                changed = true
            }
            if changed {
                let joined = lines.joined(separator: usesCRLF ? "\r\n" : "\n")
                if forceUTF16LEForKS && fileURL.pathExtension.lowercased() == "ks" {
                    var outData = Data([0xFF, 0xFE])
                    if let body = joined.data(using: .utf16LittleEndian) {
                        outData.append(body)
                    }
                    try outData.write(to: fileURL, options: .atomic)
                } else {
                    try joined.write(to: fileURL, atomically: true, encoding: .utf8)
                }
                patchedFiles += 1
            }
        }
        return (applied, patchedFiles)
    }
}
