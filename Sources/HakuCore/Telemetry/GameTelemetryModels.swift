import Foundation

public enum GameFPSSource: String, Codable, Sendable, Hashable {
    case companionRenderHook
    case webRuntimeRAF
    case unavailable

    public func localizedLabel(_ lang: AppLanguage) -> String {
        switch self {
        case .companionRenderHook:
            return L10n.t("原生渲染层实时", "Native Render Hook", lang)
        case .webRuntimeRAF:
            return L10n.t("WebRuntime rAF 实时", "WebRuntime rAF Live", lang)
        case .unavailable:
            return L10n.t("待渲染帧输出", "Waiting for frames", lang)
        }
    }
}

public struct GameSessionTelemetry: Equatable, Sendable {
    public static let maxHistorySamples = 30

    public let sessionID: UUID
    public let gameTitle: String
    public let backend: RuntimeBackend
    public let rootPID: pid_t?
    public let processCount: Int
    public let fps: Double?
    public let fpsSource: GameFPSSource
    public let memoryBytes: UInt64
    public let cpuPercent: Double
    public let gpuUtilizationPercent: Double?
    public let gpuMemoryBytes: UInt64?
    public let fpsHistory: [Double]
    public let cpuHistory: [Double]
    public let gpuHistory: [Double]
    public let memoryHistoryMB: [Double]
    public let hookAttached: Bool
    public let audioHookActive: Bool
    public let renderWidth: Int
    public let renderHeight: Int
    public let nativeUpscaleBackend: NativeUpscaleBackend
    public let upscaleOutWidth: Int
    public let upscaleOutHeight: Int
    public let windowResizedActive: Bool
    public let presentation: PresentationInfo?
    public let upscalePassesApplied: UInt32
    public let sampledAt: Date

    public init(
        sessionID: UUID,
        gameTitle: String,
        backend: RuntimeBackend,
        rootPID: pid_t? = nil,
        processCount: Int = 1,
        fps: Double? = nil,
        fpsSource: GameFPSSource = .unavailable,
        memoryBytes: UInt64 = 0,
        cpuPercent: Double = 0,
        gpuUtilizationPercent: Double? = nil,
        gpuMemoryBytes: UInt64? = nil,
        fpsHistory: [Double] = [],
        cpuHistory: [Double] = [],
        gpuHistory: [Double] = [],
        memoryHistoryMB: [Double] = [],
        hookAttached: Bool = false,
        audioHookActive: Bool = false,
        renderWidth: Int = 0,
        renderHeight: Int = 0,
        nativeUpscaleBackend: NativeUpscaleBackend = .off,
        upscaleOutWidth: Int = 0,
        upscaleOutHeight: Int = 0,
        windowResizedActive: Bool = false,
        presentation: PresentationInfo? = nil,
        upscalePassesApplied: UInt32 = 0,
        sampledAt: Date = Date()
    ) {
        self.sessionID = sessionID
        self.gameTitle = gameTitle
        self.backend = backend
        self.rootPID = rootPID
        self.processCount = max(0, processCount)
        self.fps = fps
        self.fpsSource = fpsSource
        self.memoryBytes = memoryBytes
        self.cpuPercent = cpuPercent
        self.gpuUtilizationPercent = gpuUtilizationPercent
        self.gpuMemoryBytes = gpuMemoryBytes
        self.fpsHistory = fpsHistory
        self.cpuHistory = cpuHistory
        self.gpuHistory = gpuHistory
        self.memoryHistoryMB = memoryHistoryMB
        self.hookAttached = hookAttached
        self.audioHookActive = audioHookActive
        self.renderWidth = renderWidth
        self.renderHeight = renderHeight
        self.nativeUpscaleBackend = nativeUpscaleBackend
        self.upscaleOutWidth = upscaleOutWidth
        self.upscaleOutHeight = upscaleOutHeight
        self.windowResizedActive = windowResizedActive
        self.presentation = presentation
        self.upscalePassesApplied = upscalePassesApplied
        self.sampledAt = sampledAt
    }

    public var memoryMB: Double {
        Double(memoryBytes) / (1024.0 * 1024.0)
    }

    public var formattedFPS: String {
        guard let fps, fps.isFinite, fps >= 0 else { return "—" }
        return "\(Int(fps.rounded()))"
    }

    public var formattedMemory: String {
        let mb = memoryMB
        if mb >= 1024.0 {
            return String(format: "%.2f GB", mb / 1024.0)
        }
        return "\(Int(mb.rounded())) MB"
    }

    public var compactMemory: String {
        let mb = memoryMB
        if mb >= 1024.0 {
            return String(format: "%.1fG", mb / 1024.0)
        }
        return "\(Int(mb.rounded()))M"
    }

    public var formattedCPU: String {
        "\(Int(cpuPercent.rounded()))%"
    }

    public var formattedGPU: String {
        guard let gpu = gpuUtilizationPercent, gpu.isFinite, gpu >= 0 else { return "—" }
        return "\(Int(gpu.rounded()))%"
    }

    public var formattedGPUMemory: String? {
        guard let bytes = gpuMemoryBytes, bytes > 0 else { return nil }
        let mb = Double(bytes) / (1024.0 * 1024.0)
        if mb >= 1024.0 {
            return String(format: "%.2f GB", mb / 1024.0)
        }
        return "\(Int(mb.rounded())) MB"
    }

    public static func appendSample(_ value: Double, to history: [Double], maxCount: Int = maxHistorySamples) -> [Double] {
        guard value.isFinite else { return history }
        var next = history
        next.append(value)
        if next.count > maxCount {
            next.removeFirst(next.count - maxCount)
        }
        return next
    }
}

public struct AggregateGameTelemetry: Equatable, Sendable {
    public let activeGameCount: Int
    public let totalProcessCount: Int
    public let totalMemoryBytes: UInt64
    public let totalCPUPercent: Double
    public let gpuUtilizationPercent: Double?
    public let gpuMemoryBytes: UInt64?
    public let totalMemoryHistoryMB: [Double]
    public let totalCPUHistory: [Double]
    public let gpuHistory: [Double]
    public let sampledAt: Date

    public init(
        activeGameCount: Int,
        totalProcessCount: Int,
        totalMemoryBytes: UInt64,
        totalCPUPercent: Double,
        gpuUtilizationPercent: Double? = nil,
        gpuMemoryBytes: UInt64? = nil,
        totalMemoryHistoryMB: [Double] = [],
        totalCPUHistory: [Double] = [],
        gpuHistory: [Double] = [],
        sampledAt: Date = Date()
    ) {
        self.activeGameCount = max(0, activeGameCount)
        self.totalProcessCount = max(0, totalProcessCount)
        self.totalMemoryBytes = totalMemoryBytes
        self.totalCPUPercent = max(0.0, totalCPUPercent)
        self.gpuUtilizationPercent = gpuUtilizationPercent
        self.gpuMemoryBytes = gpuMemoryBytes
        self.totalMemoryHistoryMB = totalMemoryHistoryMB
        self.totalCPUHistory = totalCPUHistory
        self.gpuHistory = gpuHistory
        self.sampledAt = sampledAt
    }

    public var totalMemoryMB: Double {
        Double(totalMemoryBytes) / (1024.0 * 1024.0)
    }

    public var formattedTotalMemory: String {
        let mb = totalMemoryMB
        if mb >= 1024.0 {
            return String(format: "%.2f GB", mb / 1024.0)
        }
        return "\(Int(mb.rounded())) MB"
    }

    public var compactTotalMemory: String {
        let mb = totalMemoryMB
        if mb >= 1024.0 {
            return String(format: "%.1fG", mb / 1024.0)
        }
        return "\(Int(mb.rounded()))M"
    }

    public var formattedTotalCPU: String {
        "\(Int(totalCPUPercent.rounded()))%"
    }

    public var formattedGPU: String {
        guard let gpu = gpuUtilizationPercent, gpu.isFinite, gpu >= 0 else { return "—" }
        return "\(Int(gpu.rounded()))%"
    }

    public var formattedGPUMemory: String? {
        guard let bytes = gpuMemoryBytes, bytes > 0 else { return nil }
        let mb = Double(bytes) / (1024.0 * 1024.0)
        if mb >= 1024.0 {
            return String(format: "%.2f GB", mb / 1024.0)
        }
        return "\(Int(mb.rounded())) MB"
    }
}
