import Darwin
import Foundation

public struct HakuSessionSHMRaw {
    public var magic: UInt32
    public var version: UInt32
    public var speedMultiplier: Float
    public var volume: Float
    public var muted: UInt32
    public var upscaleMode: UInt32
    public var flags: UInt32
    public var upscaleScaleFactor: Float
    public var hookAttached: UInt32
    public var gamePID: UInt32
    public var measuredFPS: Float
    public var renderWidth: UInt32
    public var renderHeight: UInt32
    public var audioHookActive: UInt32
    public var audioCallbackCount: UInt64
    public var frameCount: UInt64
    public var lastFrameTimeNs: UInt64
    public var lastHeartbeatNs: UInt64
    public var activeAudioUnits: UInt32
    public var ksdHookActive: UInt32
    public var upscaleActiveBackend: UInt32
    public var upscaleSrcWidth: UInt32
    public var upscaleSrcHeight: UInt32
    public var upscalePassesApplied: UInt32
    public var upscaleOutWidth: UInt32
    public var upscaleOutHeight: UInt32
    public var windowResizedActive: UInt32
    public var reservedStat0: UInt32
    public var requestRevision: UInt32 = 0
    public var limitWidth: UInt32 = 0
    public var reportedRevision: UInt32 = 0
    public var displayWidth: UInt32 = 0
    public var displayHeight: UInt32 = 0
    public var presentationState: UInt32 = 0
    public var stageCount: UInt32 = 0
    public var reportSequence: UInt32 = 0


    public init() {
        self.magic = 0x4841_4B55
        self.version = 2
        self.speedMultiplier = 1.0
        self.volume = 1.0
        self.muted = 0
        self.upscaleMode = 0
        self.flags = 0x7
        self.upscaleScaleFactor = 1.0
        self.hookAttached = 0
        self.gamePID = 0
        self.measuredFPS = 0
        self.renderWidth = 0
        self.renderHeight = 0
        self.audioHookActive = 0
        self.audioCallbackCount = 0
        self.frameCount = 0
        self.lastFrameTimeNs = 0
        self.lastHeartbeatNs = 0
        self.activeAudioUnits = 0
        self.ksdHookActive = 0
        self.upscaleActiveBackend = 0
        self.upscaleSrcWidth = 0
        self.upscaleSrcHeight = 0
        self.upscalePassesApplied = 0
        self.upscaleOutWidth = 0
        self.upscaleOutHeight = 0
        self.windowResizedActive = 0
        self.reservedStat0 = 0
    }
}

public enum NativeUpscaleBackend: UInt32, Sendable, Hashable {
    case off = 0
    case metalFX = 1
    case metalFSR1 = 2
    case metalPixel = 3
    case passthroughScaled = 4

    public func badgeLabel(_ lang: AppLanguage) -> String {
        switch self {
        case .off:
            return L10n.t("未启用超分", "Upscaling Off", lang)
        case .metalFX:
            return L10n.t("MetalFX 硬件超分", "MetalFX Hardware HD", lang)
        case .metalFSR1:
            return L10n.t("FSR 1 兼容 · EASU", "FSR 1 compatible · EASU", lang)
        case .metalPixel:
            return L10n.t("Metal 像素锐化", "Metal Pixel HD", lang)
        case .passthroughScaled:
            return L10n.t("原画等比缩放", "Native Aspect Scale", lang)
        }
    }
}

public struct CompanionTelemetrySnapshot: Equatable, Sendable {
    public let hookAttached: Bool
    public let gamePID: pid_t?
    public let measuredFPS: Double
    public let renderWidth: Int
    public let renderHeight: Int
    public let audioHookActive: Bool
    public let audioCallbackCount: UInt64
    public let frameCount: UInt64
    public let activeAudioUnits: Int
    public let ksdHookActive: Bool
    public let isFrameFresh: Bool
    public let upscaleActiveBackend: NativeUpscaleBackend
    public let upscaleSrcWidth: Int
    public let upscaleSrcHeight: Int
    public let upscaleOutWidth: Int
    public let upscaleOutHeight: Int
    public let windowResizedActive: Bool
    public let presentation: PresentationInfo?
    public let upscalePassesApplied: UInt32

    public init(
        hookAttached: Bool = false,
        gamePID: pid_t? = nil,
        measuredFPS: Double = 0,
        renderWidth: Int = 0,
        renderHeight: Int = 0,
        audioHookActive: Bool = false,
        audioCallbackCount: UInt64 = 0,
        frameCount: UInt64 = 0,
        activeAudioUnits: Int = 0,
        ksdHookActive: Bool = false,
        isFrameFresh: Bool = false,
        upscaleActiveBackend: NativeUpscaleBackend = .off,
        upscaleSrcWidth: Int = 0,
        upscaleSrcHeight: Int = 0,
        upscaleOutWidth: Int = 0,
        upscaleOutHeight: Int = 0,
        windowResizedActive: Bool = false,
        presentation: PresentationInfo? = nil,
        upscalePassesApplied: UInt32 = 0
    ) {
        self.hookAttached = hookAttached
        self.gamePID = gamePID
        self.measuredFPS = measuredFPS
        self.renderWidth = renderWidth
        self.renderHeight = renderHeight
        self.audioHookActive = audioHookActive
        self.audioCallbackCount = audioCallbackCount
        self.frameCount = frameCount
        self.activeAudioUnits = activeAudioUnits
        self.ksdHookActive = ksdHookActive
        self.isFrameFresh = isFrameFresh
        self.upscaleActiveBackend = upscaleActiveBackend
        self.upscaleSrcWidth = upscaleSrcWidth
        self.upscaleSrcHeight = upscaleSrcHeight
        self.upscaleOutWidth = upscaleOutWidth
        self.upscaleOutHeight = upscaleOutHeight
        self.windowResizedActive = windowResizedActive
        self.presentation = presentation
        self.upscalePassesApplied = upscalePassesApplied
    }
}

public final class SessionControlChannel: @unchecked Sendable {
    public static let flagEnableSpeed: UInt32 = 1 << 0
    public static let flagEnableAudio: UInt32 = 1 << 1
    public static let flagEnableRender: UInt32 = 1 << 2

    public let sessionID: UUID
    public let fileURL: URL

    private let lock = NSLock()
    private var mappedPtr: UnsafeMutablePointer<HakuSessionSHMRaw>?
    private var isClosed = false

    private static let timebaseFactor: Double = {
        var tb = mach_timebase_info_data_t()
        mach_timebase_info(&tb)
        guard tb.denom != 0 else { return 1.0 }
        return Double(tb.numer) / Double(tb.denom)
    }()

    public init?(sessionID: UUID, directoryURL: URL? = nil, renderEnabled: Bool = true) {
        let baseDir: URL
        if let directoryURL {
            baseDir = directoryURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support", isDirectory: true)
            baseDir = appSupport.appendingPathComponent("HakuPlay/RuntimeIPC", isDirectory: true)
        }

        do {
            try FileManager.default.createDirectory(at: baseDir, withIntermediateDirectories: true)
        } catch {
            return nil
        }

        let shmURL = baseDir.appendingPathComponent("\(sessionID.uuidString).shm")
        let size = MemoryLayout<HakuSessionSHMRaw>.size
        guard size == 160 else { return nil }

        let fd = open(shmURL.path, O_CREAT | O_RDWR | O_TRUNC, 0o600)
        guard fd >= 0 else { return nil }
        defer { close(fd) }

        guard ftruncate(fd, off_t(size)) == 0 else {
            unlink(shmURL.path)
            return nil
        }

        let ptr = mmap(nil, size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0)
        guard ptr != MAP_FAILED, let ptr else {
            unlink(shmURL.path)
            return nil
        }

        let typed = ptr.assumingMemoryBound(to: HakuSessionSHMRaw.self)
        typed.pointee = HakuSessionSHMRaw()
        // HAKU_FLAG_ENABLE_RENDER in HakuCompanionSHM.h. Keep audio and timing independent.
        if !renderEnabled { typed.pointee.flags &= ~(1 << 2) }

        self.sessionID = sessionID
        self.fileURL = shmURL
        self.mappedPtr = typed
    }

    deinit {
        closeAndCleanup()
    }

    public func updateControl(
        speed: Double,
        volume: Double,
        muted: Bool,
        upscaleMode: UInt32? = nil,
        upscaleScaleFactor: Float? = nil,
        limitWidth: UInt32? = nil
    ) {
        lock.withLock {
            guard !isClosed, let ptr = mappedPtr else { return }
            let clampedSpeed = Float(min(5.0, max(0.5, speed)))
            let clampedVolume = Float(min(1.0, max(0.0, volume)))
            ptr.pointee.speedMultiplier = clampedSpeed
            ptr.pointee.volume = clampedVolume
            ptr.pointee.muted = muted ? 1 : 0
            let mode = upscaleMode ?? ptr.pointee.upscaleMode
            let factor = upscaleScaleFactor ?? ptr.pointee.upscaleScaleFactor
            let scale: Float = factor == 0 ? 0 : min(6, max(1, factor))
            let limit = limitWidth ?? ptr.pointee.limitWidth
            if mode != ptr.pointee.upscaleMode || scale != ptr.pointee.upscaleScaleFactor || limit != ptr.pointee.limitWidth {
                ptr.pointee.requestRevision &+= 1
                OSMemoryBarrier()
                ptr.pointee.upscaleMode = mode
                ptr.pointee.upscaleScaleFactor = scale
                ptr.pointee.limitWidth = limit
                OSMemoryBarrier()
                ptr.pointee.requestRevision &+= 1
            }
        }
    }

    public func readTelemetry() -> CompanionTelemetrySnapshot {
        lock.withLock {
            guard !isClosed, let ptr = mappedPtr else {
                return CompanionTelemetrySnapshot()
            }
            let before = ptr.pointee.reportSequence
            OSMemoryBarrier()
            let snap = ptr.pointee
            OSMemoryBarrier()
            let coherent = before == ptr.pointee.reportSequence && before & 1 == 0
                && snap.reportedRevision == snap.requestRevision && snap.presentationState != 0
            let presenting = snap.upscaleActiveBackend != 0 && snap.upscaleSrcWidth > 0 && snap.upscaleSrcHeight > 0
            let nowNs = UInt64(Double(mach_continuous_time()) * Self.timebaseFactor)
            let freshNs: UInt64 = 1_800_000_000
            let isFresh = snap.lastFrameTimeNs > 0 && nowNs >= snap.lastFrameTimeNs && (nowNs - snap.lastFrameTimeNs) <= freshNs

            return CompanionTelemetrySnapshot(
                hookAttached: snap.hookAttached != 0,
                gamePID: snap.gamePID > 0 ? pid_t(snap.gamePID) : nil,
                measuredFPS: isFresh ? Double(snap.measuredFPS) : 0.0,
                renderWidth: Int(presenting ? snap.upscaleSrcWidth : snap.renderWidth),
                renderHeight: Int(presenting ? snap.upscaleSrcHeight : snap.renderHeight),
                audioHookActive: snap.audioHookActive != 0,
                audioCallbackCount: snap.audioCallbackCount,
                frameCount: snap.frameCount,
                activeAudioUnits: Int(snap.activeAudioUnits),
                ksdHookActive: snap.ksdHookActive != 0,
                isFrameFresh: isFresh,
                upscaleActiveBackend: NativeUpscaleBackend(rawValue: snap.upscaleActiveBackend) ?? .off,
                upscaleSrcWidth: Int(snap.upscaleSrcWidth),
                upscaleSrcHeight: Int(snap.upscaleSrcHeight),
                upscaleOutWidth: Int(snap.upscaleOutWidth),
                upscaleOutHeight: Int(snap.upscaleOutHeight),
                windowResizedActive: snap.windowResizedActive != 0,
                presentation: coherent ? PresentationInfo(
                    state: .init(rawValue: Int(snap.presentationState)) ?? .waiting,
                    mode: Int(snap.upscaleMode), limit: Int(snap.limitWidth),
                    sourceWidth: Int(snap.upscaleSrcWidth), sourceHeight: Int(snap.upscaleSrcHeight),
                    workWidth: Int(snap.upscaleOutWidth), workHeight: Int(snap.upscaleOutHeight),
                    displayWidth: Int(snap.displayWidth), displayHeight: Int(snap.displayHeight),
                    stages: Int(snap.stageCount)) : nil,
                upscalePassesApplied: snap.upscalePassesApplied
            )
        }
    }

    public func closeAndCleanup() {
        lock.withLock {
            guard !isClosed else { return }
            isClosed = true
            if let ptr = mappedPtr {
                munmap(ptr, MemoryLayout<HakuSessionSHMRaw>.size)
                mappedPtr = nil
            }
            unlink(fileURL.path)
        }
    }

    public static func locateCompanionDylib() -> URL? {
        let fm = FileManager.default
        if let envPath = ProcessInfo.processInfo.environment["HAKU_COMPANION_DYLIB"],
           !envPath.isEmpty,
           fm.fileExists(atPath: envPath) {
            return URL(fileURLWithPath: envPath)
        }

        if let frameworks = Bundle.main.privateFrameworksURL {
            let bundled = frameworks.appendingPathComponent("libHakuCompanion.dylib")
            if fm.fileExists(atPath: bundled.path) {
                return bundled
            }
        }

        let bundleDirect = Bundle.main.bundleURL.appendingPathComponent("Contents/Frameworks/libHakuCompanion.dylib")
        if fm.fileExists(atPath: bundleDirect.path) {
            return bundleDirect
        }

        let cwd = URL(fileURLWithPath: fm.currentDirectoryPath, isDirectory: true)
        let devPaths = [
            cwd.appendingPathComponent(".build/companion/libHakuCompanion.dylib"),
            cwd.appendingPathComponent("dist/\(PlayfolioBrand.name).app/Contents/Frameworks/libHakuCompanion.dylib"),
            cwd.appendingPathComponent("dist/HakuPlay.app/Contents/Frameworks/libHakuCompanion.dylib")
        ]
        for path in devPaths where fm.fileExists(atPath: path.path) {
            return path
        }
        return nil
    }

    public static func supportsCompanionInjection(backend: RuntimeBackend) -> Bool {
        switch backend {
        case .microWine, .mkxpZ, .kirikiriSDL2, .onscripterYuri, .ruffle, .nwjs:
            return true
        case .wkWebView, .easyRPG, .renpySDK:
            return false
        }
    }
}
