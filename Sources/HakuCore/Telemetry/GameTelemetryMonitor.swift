import Darwin
import Foundation
import IOKit
import Observation

@MainActor
@Observable
public final class GameTelemetryMonitor {
    public struct TrackedSession: @unchecked Sendable {
        public let id: UUID
        public let title: String
        public let backend: RuntimeBackend
        public let pid: pid_t?
        public let controlChannel: SessionControlChannel?

        public init(
            id: UUID,
            title: String,
            backend: RuntimeBackend,
            pid: pid_t?,
            controlChannel: SessionControlChannel? = nil
        ) {
            self.id = id
            self.title = title
            self.backend = backend
            self.pid = pid
            self.controlChannel = controlChannel
        }
    }

    private struct LiveFPSReading {
        let fps: Double
        let source: GameFPSSource
        let updatedAt: Date
    }

    public private(set) var telemetryBySession: [UUID: GameSessionTelemetry] = [:]
    public private(set) var primaryTelemetry: GameSessionTelemetry?
    public private(set) var aggregateTelemetry: AggregateGameTelemetry?
    @ObservationIgnored public var onTelemetryUpdated: (() -> Void)?

    private var trackedSessions: [TrackedSession] = []
    private var liveFPSBySession: [UUID: LiveFPSReading] = [:]
    private var previousCPUNsBySession: [UUID: [pid_t: UInt64]] = [:]
    private var previousSampleDateBySession: [UUID: Date] = [:]
    private var lastEnvScanDateBySession: [UUID: Date] = [:]
    private var cachedSeedPIDsBySession: [UUID: Set<pid_t>] = [:]
    private var pollingTask: Task<Void, Never>?

    public init() {}

    public var isMonitoring: Bool {
        !trackedSessions.isEmpty
    }

    public func syncRunningSessions(_ sessions: [TrackedSession]) {
        trackedSessions = sessions
        let activeIDs = Set(sessions.map(\.id))

        telemetryBySession = telemetryBySession.filter { activeIDs.contains($0.key) }
        liveFPSBySession = liveFPSBySession.filter { activeIDs.contains($0.key) }
        previousCPUNsBySession = previousCPUNsBySession.filter { activeIDs.contains($0.key) }
        previousSampleDateBySession = previousSampleDateBySession.filter { activeIDs.contains($0.key) }
        lastEnvScanDateBySession = lastEnvScanDateBySession.filter { activeIDs.contains($0.key) }
        cachedSeedPIDsBySession = cachedSeedPIDsBySession.filter { activeIDs.contains($0.key) }

        if sessions.isEmpty {
            pollingTask?.cancel()
            pollingTask = nil
            primaryTelemetry = nil
            aggregateTelemetry = nil
            onTelemetryUpdated?()
            return
        }

        if let first = sessions.first {
            if let existing = telemetryBySession[first.id] {
                primaryTelemetry = existing
            }
        }

        if pollingTask == nil {
            startPollingLoop()
        }
    }

    public func reportLiveFPS(sessionID: UUID, fps: Double, source: GameFPSSource) {
        guard fps.isFinite, fps >= 0 else { return }
        let clamped = min(999.0, max(0.0, fps))
        liveFPSBySession[sessionID] = LiveFPSReading(fps: clamped, source: source, updatedAt: Date())

        if let existing = telemetryBySession[sessionID] {
            let updated = GameSessionTelemetry(
                sessionID: existing.sessionID,
                gameTitle: existing.gameTitle,
                backend: existing.backend,
                rootPID: existing.rootPID,
                processCount: existing.processCount,
                fps: clamped,
                fpsSource: source,
                memoryBytes: existing.memoryBytes,
                cpuPercent: existing.cpuPercent,
                gpuUtilizationPercent: existing.gpuUtilizationPercent,
                gpuMemoryBytes: existing.gpuMemoryBytes,
                fpsHistory: GameSessionTelemetry.appendSample(clamped, to: existing.fpsHistory),
                cpuHistory: existing.cpuHistory,
                gpuHistory: existing.gpuHistory,
                memoryHistoryMB: existing.memoryHistoryMB,
                sampledAt: Date()
            )
            telemetryBySession[sessionID] = updated
            if trackedSessions.first?.id == sessionID {
                primaryTelemetry = updated
            }
            onTelemetryUpdated?()
        }
    }

    private struct RawSessionSample: Sendable {
        let session: TrackedSession
        let shmSnap: CompanionTelemetrySnapshot?
        let seedPIDs: Set<pid_t>
        let didScanEnv: Bool
        let procStats: (memoryBytes: UInt64, cpuPercent: Double, processCount: Int, nextCPUNs: [pid_t: UInt64])
    }

    private func startPollingLoop() {
        pollingTask?.cancel()
        pollingTask = Task { [weak self] in
            while let self, !Task.isCancelled {
                await self.performAsyncSampleTick()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    public func performAsyncSampleTick() async {
        guard !trackedSessions.isEmpty else { return }
        let sessionsSnapshot = trackedSessions
        let prevCPUSnapshot = previousCPUNsBySession
        let prevDateSnapshot = previousSampleDateBySession
        let lastEnvScanSnapshot = lastEnvScanDateBySession
        let cachedSeedsSnapshot = cachedSeedPIDsBySession
        let now = Date()

        let batch = await Task.detached(priority: .utility) {
            Self.collectRawSampleBatch(
                sessions: sessionsSnapshot,
                previousCPUNsBySession: prevCPUSnapshot,
                previousSampleDateBySession: prevDateSnapshot,
                lastEnvScanDateBySession: lastEnvScanSnapshot,
                cachedSeedPIDsBySession: cachedSeedsSnapshot,
                now: now
            )
        }.value

        guard !Task.isCancelled, !trackedSessions.isEmpty else { return }
        applyRawSampleBatch(batch.samples, gpu: batch.gpu, now: now)
    }

    public func performSingleSampleTick() {
        guard !trackedSessions.isEmpty else { return }
        let now = Date()
        let batch = Self.collectRawSampleBatch(
            sessions: trackedSessions,
            previousCPUNsBySession: previousCPUNsBySession,
            previousSampleDateBySession: previousSampleDateBySession,
            lastEnvScanDateBySession: lastEnvScanDateBySession,
            cachedSeedPIDsBySession: cachedSeedPIDsBySession,
            now: now
        )
        applyRawSampleBatch(batch.samples, gpu: batch.gpu, now: now)
    }

    nonisolated private static func collectRawSampleBatch(
        sessions: [TrackedSession],
        previousCPUNsBySession: [UUID: [pid_t: UInt64]],
        previousSampleDateBySession: [UUID: Date],
        lastEnvScanDateBySession: [UUID: Date],
        cachedSeedPIDsBySession: [UUID: Set<pid_t>],
        now: Date
    ) -> (samples: [RawSessionSample], gpu: (utilizationPercent: Double?, memoryBytes: UInt64?)) {
        let gpu = sampleSystemGPU()
        var samples: [RawSessionSample] = []
        samples.reserveCapacity(sessions.count)

        for session in sessions {
            let prevCPU = previousCPUNsBySession[session.id] ?? [:]
            let prevDate = previousSampleDateBySession[session.id]
            let elapsed = prevDate.map { max(0.2, now.timeIntervalSince($0)) } ?? 1.0

            let shmSnap = session.controlChannel?.readTelemetry()
            var seedPIDs = cachedSeedPIDsBySession[session.id] ?? []
            if let companionPID = shmSnap?.gamePID, companionPID > 0 {
                seedPIDs.insert(companionPID)
            }
            seedPIDs = seedPIDs.filter { kill($0, 0) == 0 || errno == EPERM }

            let rootAlive: Bool = {
                guard let rootPID = session.pid, rootPID > 0 else { return false }
                return kill(rootPID, 0) == 0 || errno == EPERM
            }()

            let needsEnvScan: Bool
            if session.backend == .wkWebView || session.backend == .nwjs {
                needsEnvScan = false
            } else {
                let lastScan = lastEnvScanDateBySession[session.id]
                let stale = lastScan.map { now.timeIntervalSince($0) >= 5.0 } ?? true
                let noAlivePID = !rootAlive && seedPIDs.isEmpty
                needsEnvScan = noAlivePID || (session.backend == .microWine && stale) || lastScan == nil
            }

            var didScanEnv = false
            if needsEnvScan {
                seedPIDs.formUnion(findPIDsMatchingSessionEnv(sessionID: session.id))
                didScanEnv = true
            }

            let procStats = sampleProcessTree(
                rootPID: session.pid,
                extraSeedPIDs: seedPIDs,
                includeWebContentChildren: session.backend == .wkWebView,
                previousCPUNs: prevCPU,
                elapsedSeconds: elapsed
            )
            samples.append(RawSessionSample(
                session: session,
                shmSnap: shmSnap,
                seedPIDs: seedPIDs,
                didScanEnv: didScanEnv,
                procStats: procStats
            ))
        }
        return (samples, gpu)
    }

    private func applyRawSampleBatch(
        _ samples: [RawSessionSample],
        gpu: (utilizationPercent: Double?, memoryBytes: UInt64?),
        now: Date
    ) {
        let activeIDs = Set(trackedSessions.map(\.id))
        var nextMap: [UUID: GameSessionTelemetry] = [:]

        for item in samples where activeIDs.contains(item.session.id) {
            let session = item.session
            let shmSnap = item.shmSnap
            let procStats = item.procStats

            previousCPUNsBySession[session.id] = procStats.nextCPUNs
            previousSampleDateBySession[session.id] = now
            cachedSeedPIDsBySession[session.id] = item.seedPIDs
            if item.didScanEnv {
                lastEnvScanDateBySession[session.id] = now
            }

            let activeFPSReading: LiveFPSReading? = {
                if let shmSnap, shmSnap.hookAttached, shmSnap.isFrameFresh, shmSnap.measuredFPS > 0 {
                    return LiveFPSReading(fps: shmSnap.measuredFPS, source: .companionRenderHook, updatedAt: now)
                }
                guard let reading = liveFPSBySession[session.id] else { return nil }
                if now.timeIntervalSince(reading.updatedAt) <= 2.0 {
                    return reading
                }
                return nil
            }()

            let prev = telemetryBySession[session.id]
            let fpsVal = activeFPSReading?.fps
            let fpsSource = activeFPSReading?.source ?? .unavailable

            let nextFPSHistory: [Double] = if let fpsVal {
                GameSessionTelemetry.appendSample(fpsVal, to: prev?.fpsHistory ?? [])
            } else {
                prev?.fpsHistory ?? []
            }
            let nextCPUHistory = GameSessionTelemetry.appendSample(procStats.cpuPercent, to: prev?.cpuHistory ?? [])
            let nextGPUHistory: [Double] = if let gpuUtil = gpu.utilizationPercent {
                GameSessionTelemetry.appendSample(gpuUtil, to: prev?.gpuHistory ?? [])
            } else {
                prev?.gpuHistory ?? []
            }
            let memMB = Double(procStats.memoryBytes) / (1024.0 * 1024.0)
            let nextMemHistory = GameSessionTelemetry.appendSample(memMB, to: prev?.memoryHistoryMB ?? [])

            nextMap[session.id] = GameSessionTelemetry(
                sessionID: session.id,
                gameTitle: session.title,
                backend: session.backend,
                rootPID: session.pid ?? shmSnap?.gamePID,
                processCount: procStats.processCount,
                fps: fpsVal,
                fpsSource: fpsSource,
                memoryBytes: procStats.memoryBytes,
                cpuPercent: procStats.cpuPercent,
                gpuUtilizationPercent: gpu.utilizationPercent,
                gpuMemoryBytes: gpu.memoryBytes,
                fpsHistory: nextFPSHistory,
                cpuHistory: nextCPUHistory,
                gpuHistory: nextGPUHistory,
                memoryHistoryMB: nextMemHistory,
                hookAttached: shmSnap?.hookAttached ?? (session.backend == .wkWebView),
                audioHookActive: shmSnap?.audioHookActive ?? (session.backend == .wkWebView),
                renderWidth: shmSnap?.renderWidth ?? 0,
                renderHeight: shmSnap?.renderHeight ?? 0,
                nativeUpscaleBackend: shmSnap?.upscaleActiveBackend ?? .off,
                upscaleOutWidth: shmSnap?.upscaleOutWidth ?? 0,
                upscaleOutHeight: shmSnap?.upscaleOutHeight ?? 0,
                windowResizedActive: shmSnap?.windowResizedActive ?? false,
                presentation: shmSnap?.presentation,
                upscalePassesApplied: shmSnap?.upscalePassesApplied ?? 0,
                sampledAt: now
            )
        }

        telemetryBySession = nextMap
        if let firstID = trackedSessions.first?.id {
            primaryTelemetry = nextMap[firstID]
        } else {
            primaryTelemetry = nil
        }
        aggregateTelemetry = Self.buildAggregate(
            from: Array(nextMap.values),
            previous: aggregateTelemetry,
            gpu: gpu,
            now: now
        )
        onTelemetryUpdated?()
    }

    nonisolated public static func buildAggregate(
        from sessions: [GameSessionTelemetry],
        previous: AggregateGameTelemetry?,
        gpu: (utilizationPercent: Double?, memoryBytes: UInt64?),
        now: Date = Date()
    ) -> AggregateGameTelemetry? {
        guard !sessions.isEmpty else { return nil }
        var totalMem: UInt64 = 0
        var totalCPU: Double = 0
        var totalProcs = 0
        for s in sessions {
            totalMem &+= s.memoryBytes
            totalCPU += s.cpuPercent
            totalProcs += s.processCount
        }
        let totalMemMB = Double(totalMem) / (1024.0 * 1024.0)
        let memHist = GameSessionTelemetry.appendSample(totalMemMB, to: previous?.totalMemoryHistoryMB ?? [])
        let cpuHist = GameSessionTelemetry.appendSample(totalCPU, to: previous?.totalCPUHistory ?? [])
        let gpuHist: [Double] = if let gpuUtil = gpu.utilizationPercent {
            GameSessionTelemetry.appendSample(gpuUtil, to: previous?.gpuHistory ?? [])
        } else {
            previous?.gpuHistory ?? []
        }
        return AggregateGameTelemetry(
            activeGameCount: sessions.count,
            totalProcessCount: totalProcs,
            totalMemoryBytes: totalMem,
            totalCPUPercent: totalCPU,
            gpuUtilizationPercent: gpu.utilizationPercent,
            gpuMemoryBytes: gpu.memoryBytes,
            totalMemoryHistoryMB: memHist,
            totalCPUHistory: cpuHist,
            gpuHistory: gpuHist,
            sampledAt: now
        )
    }

    // MARK: - Native Darwin <libproc.h> Process Tree Sampler

    private nonisolated static let timebaseFactor: Double = {
        var info = mach_timebase_info_data_t()
        mach_timebase_info(&info)
        guard info.denom != 0 else { return 1.0 }
        return Double(info.numer) / Double(info.denom)
    }()

    nonisolated public static func collectDescendantPIDs(rootPID: pid_t) -> Set<pid_t> {
        guard rootPID > 0 else { return [] }
        var visited: Set<pid_t> = [rootPID]
        var queue: [pid_t] = [rootPID]
        var head = 0

        while head < queue.count && visited.count < 128 {
            let current = queue[head]
            head += 1

            var buffer = [pid_t](repeating: 0, count: 64)
            let bytes = proc_listpids(UInt32(PROC_PPID_ONLY), UInt32(current), &buffer, Int32(buffer.count * MemoryLayout<pid_t>.stride))
            guard bytes > 0 else { continue }
            let count = Int(bytes) / MemoryLayout<pid_t>.stride
            for idx in 0..<min(count, buffer.count) {
                let child = buffer[idx]
                if child > 0 && !visited.contains(child) {
                    visited.insert(child)
                    queue.append(child)
                }
            }
        }
        return visited
    }

    nonisolated private static func processPath(for pid: pid_t) -> String? {
        var buf = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 2)
        let len = proc_pidpath(pid, &buf, UInt32(buf.count))
        guard len > 0 else { return nil }
        let bytes = buf.prefix(Int(len)).map { UInt8(bitPattern: $0) }
        return String(decoding: bytes, as: UTF8.self)
    }

    nonisolated public static func findPIDsMatchingSessionEnv(sessionID: UUID) -> Set<pid_t> {
        let needleBytes = Array("HAKU_SESSION_ID=\(sessionID.uuidString)".utf8)
        guard !needleBytes.isEmpty else { return [] }

        let estimatedBytes = proc_listallpids(nil, 0)
        guard estimatedBytes > 0 else { return [] }
        let capacity = max(256, Int(estimatedBytes) / MemoryLayout<pid_t>.stride + 64)
        var allPIDs = [pid_t](repeating: 0, count: capacity)
        let bytesReturned = proc_listallpids(&allPIDs, Int32(allPIDs.count * MemoryLayout<pid_t>.stride))
        guard bytesReturned > 0 else { return [] }
        let count = min(allPIDs.count, Int(bytesReturned) / MemoryLayout<pid_t>.stride)

        let currentUID = getuid()
        var matched: Set<pid_t> = []
        var argBuf = [UInt8](repeating: 0, count: 16384)

        for idx in 0..<count {
            let pid = allPIDs[idx]
            guard pid > 1 else { continue }

            var bsdInfo = proc_bsdinfo()
            let infoSize = proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &bsdInfo, Int32(MemoryLayout<proc_bsdinfo>.stride))
            guard infoSize == Int32(MemoryLayout<proc_bsdinfo>.stride), bsdInfo.pbi_uid == currentUID else {
                continue
            }

            var size = argBuf.count
            var mib: [Int32] = [CTL_KERN, KERN_PROCARGS2, pid]
            let rc = argBuf.withUnsafeMutableBytes { rawBuf in
                sysctl(&mib, 3, rawBuf.baseAddress, &size, nil, 0)
            }
            guard rc == 0, size > 4 else { continue }

            let slice = argBuf[4..<min(size, argBuf.count)]
            if slice.containsSubsequence(needleBytes) {
                matched.insert(pid)
            }
        }
        return matched
    }

    nonisolated public static func sampleProcessTree(
        rootPID: pid_t?,
        extraSeedPIDs: Set<pid_t> = [],
        includeWebContentChildren: Bool,
        previousCPUNs: [pid_t: UInt64],
        elapsedSeconds: Double
    ) -> (memoryBytes: UInt64, cpuPercent: Double, processCount: Int, nextCPUNs: [pid_t: UInt64]) {
        var targetPIDs: Set<pid_t> = []

        if let rootPID, rootPID > 0 {
            targetPIDs.formUnion(collectDescendantPIDs(rootPID: rootPID))
        }
        for seed in extraSeedPIDs where seed > 0 {
            targetPIDs.formUnion(collectDescendantPIDs(rootPID: seed))
        }

        if includeWebContentChildren && targetPIDs.isEmpty {
            let selfPID = getpid()
            let family = collectDescendantPIDs(rootPID: selfPID)
            let webContentPIDs = family.filter { pid in
                guard pid != selfPID, let path = processPath(for: pid) else { return false }
                return path.contains("WebKit") || path.contains("WebContent") || path.contains("GPUProcess")
            }
            if webContentPIDs.isEmpty {
                targetPIDs = [selfPID]
            } else {
                targetPIDs = webContentPIDs
            }
        }

        guard !targetPIDs.isEmpty else {
            return (0, 0, 0, [:])
        }

        var totalMemBytes: UInt64 = 0
        var totalDeltaNs: UInt64 = 0
        var aliveCount = 0
        var nextCPUNs: [pid_t: UInt64] = [:]

        for pid in targetPIDs {
            var ru = rusage_info_v4()
            let rc = withUnsafeMutablePointer(to: &ru) { ptr in
                ptr.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                    proc_pid_rusage(pid, RUSAGE_INFO_V4, $0)
                }
            }
            guard rc == 0 else { continue }

            aliveCount += 1
            totalMemBytes &+= ru.ri_phys_footprint

            let cpuTicks = ru.ri_user_time &+ ru.ri_system_time
            let cpuNs = UInt64(Double(cpuTicks) * timebaseFactor)
            nextCPUNs[pid] = cpuNs

            if let prev = previousCPUNs[pid], cpuNs >= prev {
                totalDeltaNs &+= (cpuNs - prev)
            }
        }

        let elapsedNs = max(0.2, elapsedSeconds) * 1_000_000_000.0
        let rawPercent = (Double(totalDeltaNs) / elapsedNs) * 100.0
        let maxCoresPercent = Double(max(1, ProcessInfo.processInfo.processorCount)) * 100.0
        let clampedCPU = min(maxCoresPercent, max(0.0, rawPercent))

        return (totalMemBytes, clampedCPU, aliveCount, nextCPUNs)
    }

    // MARK: - Native IOKit IOAccelerator GPU Sampler

    nonisolated public static func sampleSystemGPU() -> (utilizationPercent: Double?, memoryBytes: UInt64?) {
        var iterator: io_iterator_t = 0
        let result = IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator)
        guard result == KERN_SUCCESS, iterator != 0 else {
            return (nil, nil)
        }
        defer { IOObjectRelease(iterator) }

        var maxUtilization: Double?
        var maxMemoryBytes: UInt64?

        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            guard let unmanaged = IORegistryEntryCreateCFProperty(service, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0),
                  let stats = unmanaged.takeRetainedValue() as? [String: Any] else {
                continue
            }

            let utilCandidate = (stats["Device Utilization %"] as? NSNumber)?.doubleValue
                ?? (stats["Renderer Utilization %"] as? NSNumber)?.doubleValue
                ?? (stats["GPU Core Utilization"] as? NSNumber)?.doubleValue
            if let utilCandidate, utilCandidate.isFinite {
                let clamped = min(100.0, max(0.0, utilCandidate))
                maxUtilization = max(maxUtilization ?? 0.0, clamped)
            }

            let memCandidate = (stats["In use system memory"] as? NSNumber)?.uint64Value
                ?? (stats["Alloc system memory"] as? NSNumber)?.uint64Value
            if let memCandidate {
                maxMemoryBytes = max(maxMemoryBytes ?? 0, memCandidate)
            }
        }

        return (maxUtilization, maxMemoryBytes)
    }
}

private extension ArraySlice where Element == UInt8 {
    func containsSubsequence(_ pattern: [UInt8]) -> Bool {
        guard !pattern.isEmpty, count >= pattern.count else { return false }
        let lastStart = endIndex - pattern.count
        var idx = startIndex
        while idx <= lastStart {
            if self[idx] == pattern[0] {
                var matched = true
                for offset in 1..<pattern.count {
                    if self[idx + offset] != pattern[offset] {
                        matched = false
                        break
                    }
                }
                if matched { return true }
            }
            idx += 1
        }
        return false
    }
}
