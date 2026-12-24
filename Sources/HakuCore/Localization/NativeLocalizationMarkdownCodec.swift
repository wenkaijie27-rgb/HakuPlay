import Foundation

public enum NativeLocalizationMarkdownCodec {
    public static func safeFileNameComponent(_ raw: String) -> String {
        let invalid = CharacterSet(charactersIn: "/\\:?%*|\"<>\n\r\t")
        let cleaned = raw.components(separatedBy: invalid).joined(separator: "_")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "Game" : String(cleaned.prefix(64))
    }

    public static func exportMarkdownChunks(
        package: LocalizationPackage,
        maxSegmentsPerChunk: Int = 120
    ) -> [LocalizationMarkdownChunk] {
        let limit = max(1, maxSegmentsPerChunk)
        var sectionBuckets: [[LocalizationSection]] = []
        var currentSections: [LocalizationSection] = []
        var currentCount = 0

        for section in package.sections where !section.segments.isEmpty {
            if section.segments.count > limit {
                if !currentSections.isEmpty {
                    sectionBuckets.append(currentSections)
                    currentSections = []
                    currentCount = 0
                }
                var idx = 0
                var part = 1
                while idx < section.segments.count {
                    let end = min(section.segments.count, idx + limit)
                    let slice = Array(section.segments[idx..<end])
                    let title = section.segments.count > limit ? "\(section.title) (\(part))" : section.title
                    sectionBuckets.append([LocalizationSection(id: section.id, title: title, segments: slice)])
                    idx = end
                    part += 1
                }
                continue
            }

            if currentCount > 0 && currentCount + section.segments.count > limit {
                sectionBuckets.append(currentSections)
                currentSections = []
                currentCount = 0
            }
            currentSections.append(section)
            currentCount += section.segments.count
        }
        if !currentSections.isEmpty {
            sectionBuckets.append(currentSections)
        }
        if sectionBuckets.isEmpty {
            return []
        }

        let total = sectionBuckets.count
        let safeTitle = safeFileNameComponent(package.gameTitle)

        return sectionBuckets.enumerated().map { offset, bucket in
            let chunkIndex = offset + 1
            let fileName = total == 1
                ? "\(safeTitle).playfolio-tl.md"
                : String(format: "%@.Part-%02d-of-%02d.playfolio-tl.md", safeTitle, chunkIndex, total)
            let count = bucket.reduce(0) { $0 + $1.segments.count }
            let md = renderChunk(package: package, sections: bucket, chunkIndex: chunkIndex, totalChunks: total)
            return LocalizationMarkdownChunk(
                id: "\(package.packageID.uuidString)-\(chunkIndex)",
                index: chunkIndex,
                total: total,
                suggestedFileName: fileName,
                segmentCount: count,
                markdown: md
            )
        }
    }

    private static func renderChunk(
        package: LocalizationPackage,
        sections: [LocalizationSection],
        chunkIndex: Int,
        totalChunks: Int
    ) -> String {
        var lines: [String] = []
        lines.append("<!-- PLAYFOLIO-TL-META v1 | package=\(package.packageID.uuidString) | game=\(package.gameID.uuidString) | adapter=\(package.adapter.rawValue) | target=\(package.targetLanguage.rawValue) | chunk=\(chunkIndex)/\(totalChunks) -->")
        lines.append("# \(package.gameTitle) — 翻译包 (\(chunkIndex)/\(totalChunks))")
        lines.append("")
        lines.append("- 目标语言：\(package.targetLanguage.localizedName(.zhHans)) (\(package.targetLanguage.englishPromptName))")
        lines.append("- 引擎格式：\(package.adapter.localizedTitle(.zhHans))")
        lines.append("- 说明：请只修改每个 `tl` 代码块内的译文，保留 `### [ID: ...]` 编号与所有控制符。")
        lines.append("")

        if !package.glossary.isEmpty {
            lines.append("## 术语表 (Glossary)")
            lines.append("| 原文 | 分类 | 译文参考 |")
            lines.append("| --- | --- | --- |")
            for entry in package.glossary.prefix(80) {
                let src = entry.source.replacingOccurrences(of: "|", with: "\\|")
                let cat = entry.category.replacingOccurrences(of: "|", with: "\\|")
                let tgt = entry.target.replacingOccurrences(of: "|", with: "\\|")
                lines.append("| \(src) | \(cat) | \(tgt) |")
            }
            lines.append("")
        }

        for section in sections {
            lines.append("## [SECTION: \(section.title)]")
            lines.append("")
            for seg in section.segments {
                if let speaker = seg.speaker?.trimmingCharacters(in: .whitespacesAndNewlines), !speaker.isEmpty {
                    lines.append("### [ID: \(seg.id)] · 说话人: \(speaker)")
                } else {
                    lines.append("### [ID: \(seg.id)]")
                }
                lines.append("> 原文：")
                for srcLine in seg.sourceText.components(separatedBy: "\n") {
                    lines.append("> \(srcLine)")
                }
                let fence = seg.sourceText.contains("```") ? "````" : "```"
                lines.append("\(fence)tl")
                lines.append(seg.sourceText)
                lines.append(fence)
                lines.append("")
            }
        }
        return lines.joined(separator: "\n")
    }

    /// Parses translated `.playfolio-tl.md` files or raw pasted LLM replies (even with prose before/after).
    public static func parseTranslatedMarkdown(_ rawText: String) -> [String: String] {
        let normalized = rawText.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let lines = normalized.components(separatedBy: "\n")

        var results: [String: String] = [:]
        var currentID: String?
        var insideFence = false
        var fenceTicks = 0
        var buffer: [String] = []

        for line in lines {
            if insideFence {
                let trimmedLeading = line.drop(while: { $0 == " " || $0 == "\t" })
                let closingTickCount = trimmedLeading.prefix(while: { $0 == "`" }).count
                if closingTickCount >= fenceTicks && trimmedLeading.dropFirst(closingTickCount).allSatisfy(\.isWhitespace) {
                    if let id = currentID {
                        results[id] = buffer.joined(separator: "\n")
                    }
                    insideFence = false
                    fenceTicks = 0
                    buffer.removeAll(keepingCapacity: true)
                    currentID = nil
                } else {
                    buffer.append(line)
                }
                continue
            }

            if let parsedID = extractSegmentID(from: line) {
                currentID = parsedID
                continue
            }

            if currentID != nil {
                let trimmedLeading = line.drop(while: { $0 == " " || $0 == "\t" })
                let tickCount = trimmedLeading.prefix(while: { $0 == "`" }).count
                if tickCount >= 3 {
                    let info = trimmedLeading.dropFirst(tickCount).trimmingCharacters(in: .whitespaces).lowercased()
                    if info.isEmpty || info == "tl" || info == "text" || info == "txt" {
                        insideFence = true
                        fenceTicks = tickCount
                        buffer.removeAll(keepingCapacity: true)
                    }
                }
            }
        }
        return results
    }

    private static func extractSegmentID(from line: String) -> String? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasPrefix("###"),
              let startRange = trimmed.range(of: "[ID:") else {
            return nil
        }
        let after = trimmed[startRange.upperBound...]
        guard let endIdx = after.firstIndex(of: "]") else { return nil }
        let id = after[..<endIdx].trimmingCharacters(in: .whitespaces)
        return id.isEmpty ? nil : id
    }

    public static func validateImport(
        translationsByID: [String: String],
        against package: LocalizationPackage
    ) -> LocalizationImportValidation {
        let all = package.allSegments
        let knownIDs = Set(all.map(\.id))
        let unknownIDs = translationsByID.keys.filter { !knownIDs.contains($0) }.sorted()

        var matched = 0
        var changed = 0
        var untranslated = 0
        var issues: [LocalizationControlCodeIssue] = []

        for seg in all {
            guard let rawTranslated = translationsByID[seg.id] else {
                untranslated += 1
                continue
            }
            matched += 1
            if rawTranslated != seg.sourceText {
                changed += 1
            } else {
                untranslated += 1
            }
            if !seg.controlTokens.isEmpty {
                let missing = seg.controlTokens.filter { !rawTranslated.contains($0) }
                if !missing.isEmpty {
                    issues.append(LocalizationControlCodeIssue(
                        id: seg.id,
                        sourceText: seg.sourceText,
                        translatedText: rawTranslated,
                        missingTokens: missing
                    ))
                }
            }
        }

        return LocalizationImportValidation(
            totalSegments: all.count,
            matchedCount: matched,
            changedCount: changed,
            untranslatedCount: untranslated,
            unknownIDs: unknownIDs,
            controlCodeIssues: issues,
            translationsByID: translationsByID
        )
    }

    public static func buildLLMPrompt(
        for package: LocalizationPackage,
        chunkIndex: Int,
        totalChunks: Int,
        language: AppLanguage
    ) -> String {
        let targetZh = package.targetLanguage.localizedName(.zhHans)
        let targetEn = package.targetLanguage.englishPromptName
        let tokens = package.allControlTokens.prefix(30)
        let tokenLineZh = tokens.isEmpty
            ? "（本卷未检测到特殊控制符，但请保留任何类似 `\\N[1]`、`{i}`、`[r]`、`%1` 的占位符。）"
            : tokens.map { "`\($0)`" }.joined(separator: "、")
        let tokenLineEn = tokens.isEmpty
            ? "(No special control codes detected, but preserve any placeholders like `\\N[1]`, `{i}`, `[r]`, `%1` verbatim.)"
            : tokens.map { "`\($0)`" }.joined(separator: ", ")

        return L10n.t(
            """
            你是一名精通日系/独立游戏本地化的专业译者。请将下面来自《\(package.gameTitle)》（\(package.adapter.localizedTitle(.zhHans))，第 \(chunkIndex)/\(totalChunks) 卷）的游戏文本翻译为**\(targetZh)**。

            【翻译要求】
            1. 结合章节标题（`## [SECTION: ...]`）、说话人与前后文保持语气、人称与剧情连贯，追求自然流畅、信达雅。
            2. 严格统一顶部「术语表 (Glossary)」中的角色名、地名与道具译名；若术语表某项译文为空，请先确定统一译法并在整卷贯彻。
            3. **绝对禁止删除或修改控制符/变量占位符**，本游戏检测到以下控制符必须原样保留：\(tokenLineZh)
            4. 保持原本的换行数量与断句节奏，不要添加译注或多余解释。

            【输出格式要求（严格遵守以便 Playfolio 自动回导）】
            - 必须原样保留每一条 `### [ID: ...]` 标题行；
            - 将译文写入对应标题下方的 ` ```tl ... ``` ` 代码块中；
            - 不要修改 ID 编号，不要遗漏任何条目。

            准备好后请直接输出翻译后的 Markdown 内容：
            """,
            """
            You are an expert video game localization translator. Translate the following text from "\(package.gameTitle)" (\(package.adapter.localizedTitle(.en)), Part \(chunkIndex)/\(totalChunks)) into natural, expressive **\(targetEn)**.

            [Translation Rules]
            1. Use each `## [SECTION: ...]` header, speaker label, and surrounding dialogue to preserve character voice, pronouns, and narrative flow.
            2. Keep names/places/items strictly consistent with the Glossary table at the top of the file.
            3. **Preserve ALL engine control codes and placeholders verbatim**: \(tokenLineEn)
            4. Maintain natural line breaks and pacing. Do not add translator notes or commentary.

            [Strict Output Format (for automatic Playfolio import)]
            - Keep every `### [ID: ...]` header unchanged.
            - Put the translation inside the matching ` ```tl ... ``` ` fenced code block.
            - Do not alter or omit any ID.

            Output the translated Markdown directly:
            """,
            language
        )
    }
}
