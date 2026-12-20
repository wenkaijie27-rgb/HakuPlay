import Darwin
import Foundation
import Testing
@testable import HakuCore

@Suite("Adaptive presentation")
struct EnhancementTests {
    @MainActor @Test func legacyAndNewPreferencesRoundTrip() throws {
        let name = "Playfolio.tests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let prefs = AppSettings(defaults: defaults)
        #expect(prefs.defaultUpscaleFactor == .off1x && prefs.enhancementMode == nil)
        prefs.defaultUpscaleFactor = .x6
        prefs.upscaleStyle = .retroPixel
        let legacy = prefs.makeSnapshot()
        prefs.enhancementMode = .automatic
        prefs.enhancementLimit = .compact
        let loaded = AppSettings(defaults: defaults)
        #expect(loaded.enhancementMode == .automatic && loaded.enhancementLimit == .compact)
        let snapshot = try JSONDecoder().decode(HakuPlaySettingsSnapshot.self,
            from: JSONEncoder().encode(loaded.makeSnapshot()))
        loaded.applySnapshot(legacy)
        #expect(loaded.enhancementMode == nil)
        loaded.applySnapshot(snapshot)
        #expect(loaded.enhancementMode == .automatic && loaded.enhancementLimit == .compact)
        #expect(loaded.defaultUpscaleFactor == .x6 && loaded.upscaleStyle == .retroPixel)
    }

    @Test func revisionsRejectStaleOrPartialFrames() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let channel = try #require(SessionControlChannel(sessionID: UUID(), directoryURL: dir))
        defer { channel.closeAndCleanup() }
        channel.updateControl(speed: 1, volume: 1, muted: false, upscaleMode: 1, upscaleScaleFactor: 0)
        let handle = try FileHandle(forUpdating: channel.fileURL)
        defer { try? handle.close() }
        var raw = try Data(contentsOf: channel.fileURL).withUnsafeBytes { $0.loadUnaligned(as: HakuSessionSHMRaw.self) }
        #expect(raw.version == 2 && raw.upscaleScaleFactor == 0 && raw.requestRevision == 2)
        #expect(MemoryLayout<HakuSessionSHMRaw>.offset(of: \.requestRevision) == 128)
        raw.presentationState = 1
        raw.upscaleActiveBackend = 2
        raw.upscaleSrcWidth = 640
        raw.upscaleSrcHeight = 480
        raw.upscaleOutWidth = 1280
        raw.upscaleOutHeight = 960
        raw.displayWidth = 1920
        raw.displayHeight = 1440
        raw.reportedRevision = raw.requestRevision
        raw.reportSequence = 1
        try handle.write(contentsOf: withUnsafeBytes(of: raw) { Data($0) })
        #expect(channel.readTelemetry().presentation == nil)
        raw.reportSequence = 2
        try handle.seek(toOffset: 0)
        try handle.write(contentsOf: withUnsafeBytes(of: raw) { Data($0) })
        channel.updateControl(speed: 1, volume: 0.2, muted: true)
        let info = try #require(channel.readTelemetry().presentation)
        #expect(info.displayWidth == 1920 && info.workWidth == 1280 && info.sourceWidth == 640)
        channel.updateControl(speed: 1, volume: 1, muted: false, limitWidth: 1280)
        #expect(channel.readTelemetry().presentation == nil)
    }

    @MainActor @Test func labelsFollowTheSessionAndAcknowledgement() {
        let g = GameEntry(title: "Demo", rootPath: "/tmp", engine: .windowsNative)
        let run = RunningSession(game: g, backend: .microWine)
        for mode in EnhancementMode.allCases {
            #expect(EnhancementMode(mode.factor, mode.style) == mode)
        }
        run.upscaleFactor = .adaptive
        let info = PresentationInfo(state: .active, mode: 1, sourceWidth: 640, sourceHeight: 480,
                                    workWidth: 1280, workHeight: 960, displayWidth: 1920, displayHeight: 1440)
        func report(_ id: UUID) -> GameSessionTelemetry {
            GameSessionTelemetry(sessionID: id, gameTitle: "Demo", backend: .microWine,
                                 nativeUpscaleBackend: .metalFSR1, presentation: info)
        }
        #expect(run.displayBadge(.zhHans, telemetry: report(UUID())) == "待机")
        #expect(run.displayBadge(.zhHans, telemetry: report(run.id)) == "自动")
        run.upscaleStyle = .retroPixel
        #expect(run.displayBadge(.zhHans, telemetry: report(run.id)) == "待机")
        #expect(!RunningSession(game: g, backend: .easyRPG).allowsEnhancement)
    }

    @Test func staleFramesClearMeasuredFPS() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let channel = try #require(SessionControlChannel(sessionID: UUID(), directoryURL: dir))
        defer { channel.closeAndCleanup() }
        let handle = try FileHandle(forUpdating: channel.fileURL)
        defer { try? handle.close() }

        var info = mach_timebase_info_data_t()
        mach_timebase_info(&info)
        let factor = info.denom != 0 ? Double(info.numer) / Double(info.denom) : 1.0
        let nowNs = UInt64(Double(mach_continuous_time()) * factor)

        var raw = try Data(contentsOf: channel.fileURL).withUnsafeBytes { $0.loadUnaligned(as: HakuSessionSHMRaw.self) }
        raw.hookAttached = 1
        raw.measuredFPS = 48.5
        raw.lastFrameTimeNs = nowNs > 5_000_000_000 ? nowNs - 5_000_000_000 : 1
        try handle.seek(toOffset: 0)
        try handle.write(contentsOf: withUnsafeBytes(of: raw) { Data($0) })

        let staleSnap = channel.readTelemetry()
        #expect(staleSnap.isFrameFresh == false)
        #expect(staleSnap.measuredFPS == 0.0)

        raw.lastFrameTimeNs = UInt64(Double(mach_continuous_time()) * factor)
        try handle.seek(toOffset: 0)
        try handle.write(contentsOf: withUnsafeBytes(of: raw) { Data($0) })

        let freshSnap = channel.readTelemetry()
        #expect(freshSnap.isFrameFresh == true)
        #expect(freshSnap.measuredFPS > 48.0)
    }

    @Test func originalPresentationCoherence() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let channel = try #require(SessionControlChannel(sessionID: UUID(), directoryURL: dir))
        defer { channel.closeAndCleanup() }
        let handle = try FileHandle(forUpdating: channel.fileURL)
        defer { try? handle.close() }

        var raw = try Data(contentsOf: channel.fileURL).withUnsafeBytes { $0.loadUnaligned(as: HakuSessionSHMRaw.self) }
        raw.presentationState = 5
        raw.upscaleActiveBackend = 0
        raw.upscaleSrcWidth = 640
        raw.upscaleSrcHeight = 480
        raw.upscaleOutWidth = 0
        raw.upscaleOutHeight = 0
        raw.displayWidth = 1280
        raw.displayHeight = 960
        raw.reportedRevision = raw.requestRevision
        raw.reportSequence = 2
        try handle.seek(toOffset: 0)
        try handle.write(contentsOf: withUnsafeBytes(of: raw) { Data($0) })

        let info = try #require(channel.readTelemetry().presentation)
        #expect(info.state == .original)
        #expect(info.sourceWidth == 640 && info.sourceHeight == 480)
        #expect(info.displayWidth == 1280 && info.displayHeight == 960)
    }
}
