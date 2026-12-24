import Foundation

public enum AIDiagnosticPromptTemplate: String, CaseIterable, Identifiable, Sendable {
    case guideMe
    case localAgent
    case githubIssue

    public var id: String { rawValue }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .guideMe:
            return L10n.t("引导我逐步排障 (ChatGPT / Gemini / Claude)", "Guide Me Step-by-Step (Web LLMs)", lang)
        case .localAgent:
            return L10n.t("本机 AI Agent 深度排查 (Antigravity / Codex / Claude Code)", "Local AI Agent (Antigravity / Codex / Claude Code)", lang)
        case .githubIssue:
            return L10n.t("源码级 Bug 报告 (GitHub Issue)", "Source-Level Bug Report (GitHub Issue)", lang)
        }
    }

    public func shortTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .guideMe:
            return L10n.t("引导我排障", "Guide Me", lang)
        case .localAgent:
            return L10n.t("本机 Agent 排查", "Local Agent", lang)
        case .githubIssue:
            return L10n.t("GitHub Bug 报告", "Bug Report", lang)
        }
    }

    public func localizedSubtitle(_ lang: AppLanguage) -> String {
        switch self {
        case .guideMe:
            return L10n.t("附带精确设置路径与安全 playfolio-fix.json 模板，适合直接粘贴给网页版大模型。", "Includes exact Settings UI paths & safe playfolio-fix.json output format for web LLMs.", lang)
        case .localAgent:
            return L10n.t("暴露本机绝对日志/配置路径、只读 --cli 命令与 commit 固定源码链接，适合本机编程 Agent。", "Includes real local paths, read-only --cli commands & commit-pinned source URLs for coding agents.", lang)
        case .githubIssue:
            return L10n.t("生成已脱敏的精简复现报告，可直接粘贴提交 GitHub Issue。", "Generates a clean redacted reproduction report ready for GitHub Issues.", lang)
        }
    }

    public var systemImage: String {
        switch self {
        case .guideMe: "bubble.left.and.text.bubble.right.fill"
        case .localAgent: "terminal.fill"
        case .githubIssue: "ant.fill"
        }
    }
}

public enum DiagnosticSymptom: String, CaseIterable, Identifiable, Codable, Sendable {
    case cannotLaunchOrCrash
    case blackScreenOrMissingVisual
    case stutterOrLowFPS
    case audioIssue
    case garbledTextOrFont
    case inputOrCursorIssue
    case saveOrLoadIssue
    case blurryOrScalingIssue

    public var id: String { rawValue }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .cannotLaunchOrCrash:
            return L10n.t("打不开 / 秒闪退", "Won't Launch / Instant Crash", lang)
        case .blackScreenOrMissingVisual:
            return L10n.t("黑屏 / 白屏 / 画面缺失", "Black/White Screen / Missing Visuals", lang)
        case .stutterOrLowFPS:
            return L10n.t("卡顿 / 掉帧", "Stutter / Low FPS", lang)
        case .audioIssue:
            return L10n.t("无声音 / 音频异常", "No Audio / Sound Glitch", lang)
        case .garbledTextOrFont:
            return L10n.t("文字乱码 / 字体缺字", "Garbled Text / Missing Fonts", lang)
        case .inputOrCursorIssue:
            return L10n.t("鼠标 / 手柄不跟手", "Mouse / Controller Input Issue", lang)
        case .saveOrLoadIssue:
            return L10n.t("存档 / 读档异常", "Save / Load Failure", lang)
        case .blurryOrScalingIssue:
            return L10n.t("画面模糊 / 缩放异常", "Blurry / Scaling Issue", lang)
        }
    }

    public var systemImage: String {
        switch self {
        case .cannotLaunchOrCrash: "bolt.slash.fill"
        case .blackScreenOrMissingVisual: "rectangle.slash.fill"
        case .stutterOrLowFPS: "tortoise.fill"
        case .audioIssue: "speaker.slash.fill"
        case .garbledTextOrFont: "character.textbox"
        case .inputOrCursorIssue: "cursorarrow.click.badge.clock"
        case .saveOrLoadIssue: "externaldrive.badge.xmark"
        case .blurryOrScalingIssue: "viewfinder.trianglebadge.exclamationmark"
        }
    }
}

public struct AIDiagnosticContext: Sendable {
    public var game: GameEntry?
    public var session: StoredDiagnosticSession?
    public var liveLogText: String?
    public var filteredErrors: [String]
    public var resolvedPreview: ResolvedLaunchPreview?
    public var hardware: HardwareProfile
    public var appVersion: String
    public var appBuild: String
    public var gitCommit: String
    public var gitRepoURL: String
    public var appBundlePath: String
    public var diagnosticsRootPath: String
    public var runtimesRootPath: String
    public var savesRootPath: String
    public var localSourceRepoPath: String?
    public var userSymptoms: [DiagnosticSymptom]
    public var userDescription: String
    public var language: AppLanguage

    public init(
        game: GameEntry? = nil,
        session: StoredDiagnosticSession? = nil,
        liveLogText: String? = nil,
        filteredErrors: [String] = [],
        resolvedPreview: ResolvedLaunchPreview? = nil,
        hardware: HardwareProfile = .current(),
        appVersion: String,
        appBuild: String = PlayfolioBrand.buildNumber,
        gitCommit: String = PlayfolioBrand.gitCommit,
        gitRepoURL: String = PlayfolioBrand.gitRepoURL,
        appBundlePath: String = Bundle.main.bundlePath,
        diagnosticsRootPath: String,
        runtimesRootPath: String,
        savesRootPath: String,
        localSourceRepoPath: String? = nil,
        userSymptoms: [DiagnosticSymptom] = [],
        userDescription: String = "",
        language: AppLanguage = .zhHans
    ) {
        self.game = game
        self.session = session
        self.liveLogText = liveLogText
        self.filteredErrors = filteredErrors
        self.resolvedPreview = resolvedPreview
        self.hardware = hardware
        self.appVersion = appVersion
        self.appBuild = appBuild
        self.gitCommit = gitCommit
        self.gitRepoURL = gitRepoURL
        self.appBundlePath = appBundlePath
        self.diagnosticsRootPath = diagnosticsRootPath
        self.runtimesRootPath = runtimesRootPath
        self.savesRootPath = savesRootPath
        self.localSourceRepoPath = localSourceRepoPath
        self.userSymptoms = userSymptoms
        self.userDescription = userDescription
        self.language = language
    }
}

public struct AIDiagnosticPromptResult: Sendable, Equatable {
    public let template: AIDiagnosticPromptTemplate
    public let prompt: String
    public let charCount: Int
    public let estimatedTokens: Int
    public let redactionApplied: Bool
    public let includedLogLineCount: Int
    public let truncatedLogLines: Int
    public let sourceReferenceURLs: [String]
}

public enum AIDiagnosticPromptBuilder {
    public nonisolated static func relevantSourceFiles(for backend: RuntimeBackend?) -> [String] {
        switch backend {
        case .wkWebView:
            return [
                "Sources/HakuWebRuntime/NodeShimScript.swift",
                "Sources/HakuWebRuntime/GameSchemeHandler.swift",
                "Sources/HakuWebRuntime/WebGameWindowController.swift"
            ]
        case .microWine:
            return [
                "Sources/HakuCore/Runtime/MicroWineManager.swift",
                "Sources/HakuCore/Runtime/RuntimeLauncher.swift",
                "Sources/HakuCompanion/HakuCompanion.m"
            ]
        default:
            return [
                "Sources/HakuCore/Runtime/RuntimeLauncher.swift",
                "Sources/HakuCore/Models/GameLaunchOverrides.swift",
                "Sources/HakuCore/Detection/EngineFingerprinter.swift"
            ]
        }
    }

    public nonisolated static func sourceURLs(repoURL: String, gitCommit: String, files: [String]) -> [String] {
        let base = repoURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let cleanedCommit = gitCommit.trimmingCharacters(in: .whitespacesAndNewlines)
        let ref = (cleanedCommit.isEmpty || cleanedCommit == "unknown") ? "main" : cleanedCommit
        return files.map { "\(base)/blob/\(ref)/\($0)" }
    }

    public nonisolated static func compactAndRedactLogs(
        _ rawLog: String,
        maxLines: Int = 120,
        maxChars: Int = 14_000
    ) -> (text: String, includedLines: Int, truncatedLines: Int) {
        let normalized = rawLog.replacingOccurrences(of: "\r\n", with: "\n")
        let rawLines = normalized.components(separatedBy: "\n")
        guard !rawLines.isEmpty, !(rawLines.count == 1 && rawLines[0].isEmpty) else {
            return ("", 0, 0)
        }

        // Step 1: Collapse consecutive duplicates.
        var collapsed: [String] = []
        collapsed.reserveCapacity(min(rawLines.count, 256))
        var i = 0
        while i < rawLines.count {
            let line = rawLines[i]
            var count = 1
            while i + count < rawLines.count && rawLines[i + count] == line {
                count += 1
            }
            if count > 1 {
                collapsed.append("\(line)  [repeated \(count) times]")
            } else {
                collapsed.append(line)
            }
            i += count
        }

        var selected: [String]
        var truncatedCount = 0
        if collapsed.count <= maxLines {
            selected = collapsed
        } else {
            let headCount = min(20, maxLines / 4)
            let tailCount = min(60, maxLines / 2)
            let headIndices = Set(0..<headCount)
            let tailStart = max(headCount, collapsed.count - tailCount)
            let tailIndices = Set(tailStart..<collapsed.count)

            let priorityKeywords = [
                "error", "fatal", "exception", "js error", "asset guard",
                "dyld", "err:", "crash", "segfault", "traceback", "blocked"
            ]
            let middleBudget = max(0, maxLines - headIndices.count - tailIndices.count)
            var middleIndices: [Int] = []
            if middleBudget > 0 {
                for idx in headCount..<tailStart {
                    let lower = collapsed[idx].lowercased()
                    if priorityKeywords.contains(where: { lower.contains($0) }) {
                        middleIndices.append(idx)
                        if middleIndices.count >= middleBudget { break }
                    }
                }
            }

            let kept = headIndices.union(tailIndices).union(middleIndices).sorted()
            selected = []
            var prev: Int?
            for idx in kept {
                if let p = prev, idx > p + 1 {
                    let skipped = idx - p - 1
                    selected.append("... [omitted \(skipped) lines] ...")
                }
                selected.append(collapsed[idx])
                prev = idx
            }
            truncatedCount = max(0, collapsed.count - kept.count)
        }

        var joined = selected.joined(separator: "\n")
        if joined.count > maxChars {
            let headLen = max(0, maxChars / 4)
            let tailLen = max(0, maxChars - headLen - 64)
            let head = String(joined.prefix(headLen))
            let tail = String(joined.suffix(tailLen))
            joined = "\(head)\n... [log truncated for length] ...\n\(tail)"
            truncatedCount = max(truncatedCount, 1)
        }

        let redacted = SensitiveDataRedactor.redact(joined)
        return (redacted, selected.count, truncatedCount)
    }

    public nonisolated static func build(
        template: AIDiagnosticPromptTemplate,
        context: AIDiagnosticContext
    ) -> AIDiagnosticPromptResult {
        let lang = context.language
        let manifest = context.session?.manifest
        let resolvedBackend = context.game?.preferredBackend
            ?? manifest.flatMap { RuntimeBackend(rawValue: $0.backend) }
        let backendLabel = resolvedBackend?.rawValue ?? manifest?.backend ?? "unknown"
        let gameTitle = context.game?.displayTitle ?? manifest?.gameTitle ?? L10n.t("（未指定游戏）", "(No game selected)", lang)
        let gameEngine = context.game?.engine.displayName ?? manifest?.gameEngine ?? "unknown"
        let gameRootPath = context.game?.rootPath ?? manifest?.gameRootPath ?? "N/A"
        let savePath = manifest?.saveDirectoryPath ?? context.savesRootPath

        let sourceFiles = relevantSourceFiles(for: resolvedBackend)
        let refURLs = sourceURLs(repoURL: context.gitRepoURL, gitCommit: context.gitCommit, files: sourceFiles)

        let rawLogSource: String = {
            if let live = context.liveLogText, !live.isEmpty {
                return live
            }
            if let session = context.session,
               let data = try? Data(contentsOf: session.runtimeLogURL),
               !data.isEmpty {
                return String(decoding: data.suffix(120_000), as: UTF8.self)
            }
            return ""
        }()

        let logSummary = compactAndRedactLogs(rawLogSource)
        let rawErrors: [String] = {
            if !context.filteredErrors.isEmpty { return context.filteredErrors }
            if let session = context.session,
               let data = try? Data(contentsOf: session.errorsURL),
               let arr = try? JSONDecoder().decode([String].self, from: data) {
                return arr
            }
            return []
        }()
        let redactedErrors = rawErrors.prefix(25).map { SensitiveDataRedactor.redact($0) }

        let exitDesc: String = {
            guard let session = context.session else { return L10n.t("未附带历史运行记录（仅凭当前配置排查）", "No run log attached (config-only)", lang) }
            let outcome = session.outcome.localizedBadge(lang)
            let time = session.formattedExactTimestamp()
            let duration = session.formattedDuration(lang)
            return "\(outcome) · \(time) · \(duration)"
        }()

        let userFeedbackBlock: String = {
            let trimmedDesc = SensitiveDataRedactor.redact(context.userDescription.trimmingCharacters(in: .whitespacesAndNewlines))
            let hasSymptoms = !context.userSymptoms.isEmpty
            let hasDesc = !trimmedDesc.isEmpty
            if !hasSymptoms && !hasDesc {
                return L10n.t(
                    "（用户未勾选现象标签或填写补充描述，请结合退出状态与日志排查。）",
                    "(No symptom tags or custom description provided; diagnose from exit status and logs.)",
                    lang
                )
            }
            var lines: [String] = []
            if hasSymptoms {
                let tags = context.userSymptoms.map { $0.localizedTitle(lang) }.joined(separator: "、")
                lines.append(L10n.t("- 已勾选现象：\(tags)", "- Reported Symptoms: \(tags)", lang))
            }
            if hasDesc {
                lines.append(L10n.t("- 用户原话描述：\n  \(trimmedDesc.replacingOccurrences(of: "\n", with: "\n  "))", "- User Description:\n  \(trimmedDesc.replacingOccurrences(of: "\n", with: "\n  "))", lang))
            }
            return lines.joined(separator: "\n")
        }()

        let memoryGB = String(format: "%.1f GB", Double(ProcessInfo.processInfo.physicalMemory) / (1024.0 * 1024.0 * 1024.0))
        let arch = context.hardware.isAppleSilicon ? "arm64 (Apple Silicon)" : "x86_64 (Intel)"
        let rosetta = context.hardware.isRosettaInstalled ? "Installed" : "Not Installed"

        let configBlock: String = {
            if let p = context.resolvedPreview {
                let envLine = p.envOverrides.isEmpty
                    ? "none"
                    : p.envOverrides.sorted(by: { $0.key < $1.key }).map { "\($0.key)=\(SensitiveDataRedactor.redact($0.value))" }.joined(separator: ", ")
                let notes = p.concurrencyNotes.isEmpty ? "" : "\n- Concurrency: \(p.concurrencyNotes.joined(separator: " | "))"
                return """
                - Backend: \(p.backend.rawValue) (\(p.scope.localizedBadge(lang)))
                - Command: \(SensitiveDataRedactor.redact(p.commandLineSummary))
                - Env Overrides: \(envLine)
                - Isolation: \(p.isolationNote)\(notes)
                """
            }
            if let m = manifest {
                let args = m.arguments.isEmpty ? "(none)" : m.arguments.joined(separator: " ")
                let envStr = m.redactedEnvironment.isEmpty
                    ? "none"
                    : m.redactedEnvironment.sorted(by: { $0.key < $1.key }).map { "\($0.key)=\($0.value)" }.joined(separator: ", ")
                return """
                - Backend: \(m.backend)
                - Executable: \(m.executablePath ?? "built-in")
                - Args: \(args)
                - Env: \(envStr)
                - Wine Prefix: \(m.winePrefixPath ?? "N/A")
                - Generated Config: \(m.generatedConfigPath ?? "N/A")
                """
            }
            return "- No launch preview or session manifest recorded yet."
        }()

        let errorBlock = redactedErrors.isEmpty
            ? "(No filtered errors recorded.)"
            : redactedErrors.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")

        let logBlock = logSummary.text.isEmpty
            ? "(No runtime log output recorded.)"
            : logSummary.text

        let rawPrompt: String
        switch template {
        case .guideMe:
            rawPrompt = buildGuideMePrompt(
                context: context,
                gameTitle: gameTitle,
                gameEngine: gameEngine,
                backendLabel: backendLabel,
                gameRootPath: gameRootPath,
                arch: arch,
                rosetta: rosetta,
                memoryGB: memoryGB,
                exitDesc: exitDesc,
                userFeedbackBlock: userFeedbackBlock,
                configBlock: configBlock,
                errorBlock: errorBlock,
                logBlock: logBlock,
                uiPaths: uiNavigationHint(for: resolvedBackend, lang: lang)
            )
        case .localAgent:
            rawPrompt = buildLocalAgentPrompt(
                context: context,
                manifest: manifest,
                gameTitle: gameTitle,
                gameEngine: gameEngine,
                backendLabel: backendLabel,
                gameRootPath: gameRootPath,
                savePath: savePath,
                arch: arch,
                rosetta: rosetta,
                memoryGB: memoryGB,
                exitDesc: exitDesc,
                userFeedbackBlock: userFeedbackBlock,
                configBlock: configBlock,
                errorBlock: errorBlock,
                logBlock: logBlock,
                sourceFiles: sourceFiles,
                sourceURLs: refURLs
            )
        case .githubIssue:
            rawPrompt = buildGitHubIssuePrompt(
                context: context,
                gameTitle: gameTitle,
                gameEngine: gameEngine,
                backendLabel: backendLabel,
                arch: arch,
                rosetta: rosetta,
                memoryGB: memoryGB,
                exitDesc: exitDesc,
                userFeedbackBlock: userFeedbackBlock,
                configBlock: configBlock,
                errorBlock: errorBlock,
                logBlock: logBlock,
                sourceURLs: refURLs
            )
        }

        let finalPrompt = SensitiveDataRedactor.redact(rawPrompt)
        let redactionApplied = (finalPrompt != rawPrompt)
            || finalPrompt.contains("[REDACTED]")
            || (rawLogSource != logSummary.text && logSummary.text.contains("[REDACTED]"))
        let estimatedTokens = max(1, (finalPrompt.count + 3) / 4)

        return AIDiagnosticPromptResult(
            template: template,
            prompt: finalPrompt,
            charCount: finalPrompt.count,
            estimatedTokens: estimatedTokens,
            redactionApplied: redactionApplied,
            includedLogLineCount: logSummary.includedLines,
            truncatedLogLines: logSummary.truncatedLines,
            sourceReferenceURLs: refURLs
        )
    }

    private nonisolated static func uiNavigationHint(for backend: RuntimeBackend?, lang: AppLanguage) -> String {
        let base = "游戏库 → 游戏卡片 ⚙ 游戏配置 (Game Configuration) | 设置 (⌘,) → 高级 → 引擎高级默认 (Engine Defaults)"
        switch backend {
        case .wkWebView:
            return "\(base)\n- 可调项：切换后端 (WKWebView / NW.js)、缺失图片守卫 (enableMissingImageGuard)、音频兄弟回退 (enableAudioSiblingFallback)"
        case .microWine:
            return "\(base)\n- 可调项：图形后端 (Auto / DXMT / WineD3D)、容器前缀模式 (Shared / Isolated)、Windows 版本、Locale、ESync、Retina 模式、MouseWarpOverride、DXMT MetalFX"
        case .mkxpZ:
            return "\(base)\n- 可调项：smoothScaling、vsync、fixedAspectRatio、frameSkip、solidFonts"
        case .easyRPG:
            return "\(base)\n- 可调项：pauseOnFocusLost、vsync、fpsLimit、disableAudio、disableRTP、textEncoding"
        case .kirikiriSDL2:
            return "\(base)\n- 可调项：renderer (metal / opengl)、highDPI、切换至 Micro-Wine（含 Win32 DLL 插件时）"
        case .onscripterYuri:
            return "\(base)\n- 可调项：renderFontOutline、wheelDownAdvance、disableVideo、textEncoding"
        case .ruffle:
            return "\(base)\n- 可调项：quality、scaleMode、powerPreference"
        case .renpySDK:
            return "\(base)\n- 可调项：renderer (gl2 / gles2)、glVSync、performanceTest"
        case .nwjs:
            return "\(base)\n- 可调项：disableGPU、isolateUserDataDir、ignoreGPUBlocklist"
        case nil:
            return base
        }
    }

    private nonisolated static func buildGuideMePrompt(
        context: AIDiagnosticContext,
        gameTitle: String,
        gameEngine: String,
        backendLabel: String,
        gameRootPath: String,
        arch: String,
        rosetta: String,
        memoryGB: String,
        exitDesc: String,
        userFeedbackBlock: String,
        configBlock: String,
        errorBlock: String,
        logBlock: String,
        uiPaths: String
    ) -> String {
        let gameIDStr = context.game?.id.uuidString ?? context.session?.manifest.gameID.uuidString ?? "<UUID>"
        let logFileName = context.session?.manifest.runtimeLogFileName ?? "（无）"
        return """
        你是 Playfolio（macOS 原生多引擎 Windows / 独立游戏启动器）的排障专家。请优先围绕我描述的现象，结合下方脱敏后的运行记录与配置，判断最可能的根因，并**用简体中文逐步指导我调整设置**。

        ## 用户描述的问题现象（请优先针对此排查）
        \(userFeedbackBlock)

        ## 环境与版本
        - 应用：\(PlayfolioBrand.name) v\(context.appVersion) (build \(context.appBuild)) · Commit `\(context.gitCommit)`
        - 系统与硬件：macOS \(context.hardware.osVersionString) · \(arch) · RAM \(memoryGB) · Rosetta 2: \(rosetta)
        - 开源仓库：\(context.gitRepoURL)

        ## 目标游戏与本次运行记录
        - 游戏：\(gameTitle) (ID: `\(gameIDStr)`)
        - 引擎 / 当前后端：\(gameEngine) / `\(backendLabel)`
        - 游戏目录：`\(gameRootPath)`
        - 所选日志：`\(logFileName)`
        - 运行结果：\(exitDesc)

        ## 当前生效配置
        \(configBlock)

        ## 关键错误（已去重脱敏）
        \(errorBlock)

        ## 运行日志摘要（已压缩脱敏）
        ```text
        \(logBlock)
        ```

        ## Playfolio 设置入口（请使用以下真实路径指导我）
        \(uiPaths)

        ## 输出要求
        1. **先直接回应我反馈的问题现象**：用 2–3 句话说明最可能的根因（区分是游戏自身缺文件/插件、运行库兼容问题，还是 Playfolio 宿主问题）。
        2. 给出按优先级排序的操作步骤（先做可逆、风险最低的调整）。
        3. 如果可以通过修改安全配置解决，请在回复末尾额外附带一个可直接粘贴到 Playfolio「主窗口 → AI 与翻译工作台 → AI 排障助手 → 粘贴 / 导入 AI 修复方案」中的 `playfolio-fix.json` 代码块（`schemaVersion` 必须为 `1`，**禁止**包含 `dllOverrides`、`customArguments`、`executablePath`、`customUserScript` 或任何 shell 命令）：

        ```json
        {
          "schemaVersion": 1,
          "targetGameID": "\(gameIDStr)",
          "targetGameTitle": "\(gameTitle)",
          "summary": "一句话修复说明",
          "rationale": "为什么这样调整",
          "gameChanges": {
            "preferredBackend": "\(backendLabel)"
          }
        }
        ```
        """
    }

    private nonisolated static func buildLocalAgentPrompt(
        context: AIDiagnosticContext,
        manifest: SessionDiagnosticManifest?,
        gameTitle: String,
        gameEngine: String,
        backendLabel: String,
        gameRootPath: String,
        savePath: String,
        arch: String,
        rosetta: String,
        memoryGB: String,
        exitDesc: String,
        userFeedbackBlock: String,
        configBlock: String,
        errorBlock: String,
        logBlock: String,
        sourceFiles: [String],
        sourceURLs: [String]
    ) -> String {
        let gameIDStr = context.game?.id.uuidString ?? manifest?.gameID.uuidString ?? "<UUID>"
        let sessionDir = context.session?.directoryURL.path ?? "N/A"
        let manifestPath = context.session?.directoryURL.appendingPathComponent("manifest.json").path ?? "N/A"
        let runtimeLogPath = context.session?.runtimeLogURL.path ?? "N/A"
        let errorsPath = context.session?.errorsURL.path ?? "N/A"
        let latestPointer = "\(context.diagnosticsRootPath)/latest_session.json"
        let cliBin = "\(context.appBundlePath)/Contents/MacOS/Playfolio"
        let localRepoLine = (context.localSourceRepoPath?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
            ? context.localSourceRepoPath!
            : "(not configured — use pinned GitHub source URLs below)"
        let refList = zip(sourceFiles, sourceURLs).map { "- `\($0.0)` → \($0.1)" }.joined(separator: "\n")

        return """
        You are a local macOS / Swift / game-engine debugging agent inspecting a **Playfolio** game launch issue.

        ## User-Reported Issue (Investigate This First)
        \(userFeedbackBlock)

        ## Safety Constraints (STRICT)
        - Start in **read-only analysis mode**.
        - **NEVER** modify, delete, or overwrite the user's real game folder, saves, or default Wine prefix without explicit confirmation.
        - **DO NOT** suggest unsafe keys (`dllOverrides`, `customArguments`, `executablePath`, `customUserScript`, `DYLD_INSERT_LIBRARIES`) in `playfolio-fix.json`.
        - Prefer proposing configuration fixes via `playfolio-fix.json` (`schemaVersion: 1`) or MCP `propose_fix_patch` (user approves via Diff sheet + `⌘Z` undo).

        ## Local Paths & Runtime Context
        - App Bundle: `\(context.appBundlePath)` (\(PlayfolioBrand.name) v\(context.appVersion) build \(context.appBuild), commit `\(context.gitCommit)`)
        - OS / Arch / RAM / Rosetta: macOS \(context.hardware.osVersionString) / \(arch) / \(memoryGB) / \(rosetta)
        - Game: \(gameTitle) (`\(gameIDStr)`) · \(gameEngine) · Backend `\(backendLabel)` · \(exitDesc)
        - Game Root: `\(gameRootPath)`
        - Isolated Saves Root: `\(savePath)`
        - Managed Runtimes Root: `\(context.runtimesRootPath)`
        - Diagnostics Root: `\(context.diagnosticsRootPath)`
        - Latest Session Pointer: `\(latestPointer)`
        - Selected Session Dir: `\(sessionDir)`
          - Manifest: `\(manifestPath)`
          - Runtime Log: `\(runtimeLogPath)`
          - Filtered Errors: `\(errorsPath)`
        - Local Source Repo: `\(localRepoLine)`

        ## Read-Only Built-In CLI Commands
        ```bash
        "\(cliBin)" --cli diagnose latest --json
        "\(cliBin)" --cli list-games --json
        "\(cliBin)" --cli inspect-game "\(gameIDStr)" --json
        "\(cliBin)" --cli schema overrides
        "\(cliBin)" --cli validate-patch /path/to/playfolio-fix.json
        ```

        ## Relevant Playfolio Source Files (Commit-Pinned)
        \(refList)

        ## Resolved Launch Configuration
        \(configBlock)

        ## Filtered Errors (Redacted & Deduplicated)
        \(errorBlock)

        ## Compacted Runtime Log (Redacted)
        ```text
        \(logBlock)
        ```

        ## Task
        1. Investigate the user-reported issue first, cross-checking the manifest, runtime log, and relevant source files above.
        2. Identify the root cause (game asset/plugin defect vs runtime config vs Playfolio host bug).
        3. Output either:
           - A safe `playfolio-fix.json` (`schemaVersion: 1`) validated by `--cli validate-patch`, OR
           - A minimal Swift/ObjC patch proposal if the root cause is a Playfolio bug.
        """
    }

    private nonisolated static func buildGitHubIssuePrompt(
        context: AIDiagnosticContext,
        gameTitle: String,
        gameEngine: String,
        backendLabel: String,
        arch: String,
        rosetta: String,
        memoryGB: String,
        exitDesc: String,
        userFeedbackBlock: String,
        configBlock: String,
        errorBlock: String,
        logBlock: String,
        sourceURLs: [String]
    ) -> String {
        let refs = sourceURLs.map { "- \($0)" }.joined(separator: "\n")
        return """
        ### Summary
        Issue with **\(gameTitle)** on Playfolio v\(context.appVersion) (build \(context.appBuild)).

        ### User-Reported Symptoms
        \(userFeedbackBlock)

        ### Environment
        - **App**: \(PlayfolioBrand.name) v\(context.appVersion) (build \(context.appBuild)) · commit `\(context.gitCommit)`
        - **OS**: macOS \(context.hardware.osVersionString)
        - **Hardware**: \(arch) · RAM \(memoryGB) · Rosetta 2: \(rosetta)
        - **Engine / Backend**: \(gameEngine) / `\(backendLabel)`
        - **Run Result**: \(exitDesc)

        ### Effective Configuration (Redacted)
        \(configBlock)

        ### Key Errors
        \(errorBlock)

        ### Log Excerpt (Redacted & Compacted)
        ```text
        \(logBlock)
        ```

        ### Reproduction Steps
        1. Import/launch **\(gameTitle)** using `\(backendLabel)`.
        2. Observe the symptoms described above.

        ### Suspected Source References
        \(refs)
        """
    }

    // MARK: - Diagnostic Bundle (.zip)

    @discardableResult
    public nonisolated static func exportDiagnosticBundle(
        context: AIDiagnosticContext,
        store: SessionDiagnosticsStore,
        to destinationURL: URL
    ) throws -> URL {
        let fm = FileManager.default
        let staging = fm.temporaryDirectory.appendingPathComponent("playfolio-diag-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: staging) }

        let readme = """
        Playfolio Diagnostic Bundle (Redacted)
        App: \(PlayfolioBrand.name) v\(context.appVersion) (build \(context.appBuild))
        Commit: \(context.gitCommit)
        OS: macOS \(context.hardware.osVersionString)
        Hardware: \(context.hardware.isAppleSilicon ? "arm64" : "x86_64")
        Note: Sensitive API keys, tokens, and secret environment variables have been redacted.
        """
        try Data(SensitiveDataRedactor.redact(readme).utf8)
            .write(to: staging.appendingPathComponent("README_DIAGNOSTIC.txt"), options: .atomic)

        if let session = context.session {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            if let manifestData = try? encoder.encode(session.manifest) {
                let redacted = SensitiveDataRedactor.redact(String(decoding: manifestData, as: UTF8.self))
                try Data(redacted.utf8).write(to: staging.appendingPathComponent("manifest.json"), options: .atomic)
            }

            let rawLog = store.readRuntimeLog(for: session, maxBytes: 512_000)
            let mergedLog = context.liveLogText.flatMap { $0.isEmpty ? nil : $0 } ?? rawLog
            try Data(SensitiveDataRedactor.redact(mergedLog).utf8)
                .write(to: staging.appendingPathComponent("runtime.log"), options: .atomic)

            if let errData = try? Data(contentsOf: session.errorsURL) {
                let redactedErr = SensitiveDataRedactor.redact(String(decoding: errData, as: UTF8.self))
                try Data(redactedErr.utf8).write(to: staging.appendingPathComponent("errors.json"), options: .atomic)
            }

            // Copy generated runtime config only when it resides inside Application Support/HakuPlay.
            if let cfgPath = session.manifest.generatedConfigPath, !cfgPath.isEmpty {
                let cfgURL = URL(fileURLWithPath: cfgPath).standardizedFileURL
                let allowedRoot = store.rootURL.deletingLastPathComponent().standardizedFileURL.path
                var isDir: ObjCBool = false
                if cfgURL.path.hasPrefix(allowedRoot + "/"),
                   fm.fileExists(atPath: cfgURL.path, isDirectory: &isDir),
                   !isDir.boolValue,
                   let cfgData = try? Data(contentsOf: cfgURL),
                   cfgData.count <= 256_000 {
                    let redactedCfg = SensitiveDataRedactor.redact(String(decoding: cfgData, as: UTF8.self))
                    let outName = "generated_\(cfgURL.lastPathComponent)"
                    try Data(redactedCfg.utf8).write(to: staging.appendingPathComponent(outName), options: .atomic)
                }
            }
        } else {
            let logText = SensitiveDataRedactor.redact(context.liveLogText ?? "")
            try Data(logText.utf8).write(to: staging.appendingPathComponent("runtime.log"), options: .atomic)
            let errJSON = (try? JSONEncoder().encode(context.filteredErrors.map { SensitiveDataRedactor.redact($0) })) ?? Data("[]".utf8)
            try errJSON.write(to: staging.appendingPathComponent("errors.json"), options: .atomic)
        }

        if let preview = context.resolvedPreview {
            let previewObj: [String: Any] = [
                "backend": preview.backend.rawValue,
                "scope": preview.scope.rawValue,
                "commandLineSummary": SensitiveDataRedactor.redact(preview.commandLineSummary),
                "envOverrides": SensitiveDataRedactor.redactEnvironment(preview.envOverrides),
                "isolationNote": preview.isolationNote,
                "concurrencyNotes": preview.concurrencyNotes
            ]
            if let pData = try? JSONSerialization.data(withJSONObject: previewObj, options: [.prettyPrinted, .sortedKeys]) {
                try pData.write(to: staging.appendingPathComponent("launch_preview.json"), options: .atomic)
            }
        }

        let guidePrompt = build(template: .guideMe, context: context).prompt
        try Data(guidePrompt.utf8).write(to: staging.appendingPathComponent("prompt_guide_me.md"), options: .atomic)

        let agentPrompt = build(template: .localAgent, context: context).prompt
        try Data(agentPrompt.utf8).write(to: staging.appendingPathComponent("prompt_local_agent.md"), options: .atomic)

        if fm.fileExists(atPath: destinationURL.path) {
            try fm.removeItem(at: destinationURL)
        }
        try fm.createDirectory(at: destinationURL.deletingLastPathComponent(), withIntermediateDirectories: true)

        let ditto = Process()
        ditto.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        ditto.arguments = ["-c", "-k", "--sequesterRsrc", staging.path, destinationURL.path]
        let errPipe = Pipe()
        ditto.standardError = errPipe
        try ditto.run()
        ditto.waitUntilExit()
        if ditto.terminationStatus != 0 {
            let msg = String(decoding: errPipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            throw NSError(
                domain: "AIDiagnosticPromptBuilder",
                code: Int(ditto.terminationStatus),
                userInfo: [NSLocalizedDescriptionKey: "Failed to create diagnostic zip: \(msg)"]
            )
        }
        return destinationURL
    }
}
