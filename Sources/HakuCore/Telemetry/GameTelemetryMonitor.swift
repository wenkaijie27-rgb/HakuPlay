import Darwin
import Foundation
import IOKit
import Observation

@MainActor
@Observable
public final class GameTelemetryMonitor {
    public struct TrackedSession: Equatable, Sendable {
        public let id: UUID
        public let title: String
        public let backend: RuntimeBackend
        public let pid: pid_t?

        public init(id: UUID, title: String, backend: RuntimeBackend, pid: pid_t?) {
            self.id = id
            self.title = title
            self.backend = backend
            self.pid = pid
        }
    }

    private struct LiveFPSReading {
        let fps: Double
        let source: GameFPSSource
        let updatedAt: Date
    }

    public private(set) var telemetryBySession: [UUID: GameSessionTelemetry] = [:]
    public private(set) var primaryTelemetry: GameSessionTelemetry?
    @ObservationIgnored public var onTelemetryUpdated: (() -> Void)?

    private var trackedSessions: [TrackedSession] = []
    private var liveFPSBySession: [UUID: LiveFPSReading] = [:]
    private var previousCPUNsBySession: [UUID: [pid_t: UInt64]] = [:]
    private var previousSampleDateBySession: [UUID: Date] = [:]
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

        if sessions.isEmpty {
            pollingTask?.cancel()
            pollingTask = nil
            primaryTelemetry = nil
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

    public func reportUpscalerFPS(ownerPID: pid_t, windowTitle: String, fps: Double) {
        guard !trackedSessions.isEmpty, fps.isFinite, fps >= 0 else { return }
        let matched: TrackedSession? = {
            if ownerPID > 0, let direct = trackedSessions.first(where: { $0.pid == ownerPID }) {
                return direct
            }
            if ownerPID > 0 {
                for candidate in trackedSessions where candidate.pid != nil {
                    if let root = candidate.pid {
                        let tree = Self.collectDescendantPIDs(rootPID: root)
                        if tree.contains(ownerPID) {
                            return candidate
                        }
                    }
                }
            }
            if !windowTitle.isEmpty,
               let titleMatch = trackedSessions.first(where: {
                   windowTitle.localizedCaseInsensitiveContains($0.title) || $0.title.localizedCaseInsensitiveContains(windowTitle)
               }) {
                return titleMatch
            }
            return trackedSessions.first
        }()

        guard let target = matched else { return }
        reportLiveFPS(sessionID: target.id, fps: fps, source: .screenCaptureStream)
    }

    private func startPollingLoop() {
        pollingTask?.cancel()
        pollingTask = Task { [weak self] in
            while let self, !Task.isCancelled {
                self.performSingleSampleTick()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    public func performSingleSampleTick() {
        guard !trackedSessions.isEmpty else { return }

        let now = Date()
        let gpu = Self.sampleSystemGPU()
        var nextMap: [UUID: GameSessionTelemetry] = [:]

        for session in trackedSessions {
            let prevCPU = previousCPUNsBySession[session.id] ?? [:]
            let prevDate = previousSampleDateBySession[session.id]
            let elapsed = prevDate.map { max(0.2, now.timeIntervalSince($0)) } ?? 1.0

            let procStats = Self.sampleProcessTree(
                rootPID: session.pid,
                includeWebContentChildren: session.backend == .wkWebView,
                previousCPUNs: prevCPU,
                elapsedSeconds: elapsed
            )
            previousCPUNsBySession[session.id] = procStats.nextCPUNs
            previousSampleDateBySession[session.id] = now

            let activeFPSReading: LiveFPSReading? = {
                guard let reading = liveFPSBySession[session.id] else { return nil }
                if now.timeIntervalSince(reading.updatedAt) <= 3.5 {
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
                rootPID: session.pid,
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
                sampledAt: now
            )
        }

        telemetryBySession = nextMap
        if let firstID = trackedSessions.first?.id {
            primaryTelemetry = nextMap[firstID]
        } else {
            primaryTelemetry = nil
        }
        onTelemetryUpdated?()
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

    nonisolated public static func sampleProcessTree(
        rootPID: pid_t?,
        includeWebContentChildren: Bool,
        previousCPUNs: [pid_t: UInt64],
        elapsedSeconds: Double
    ) -> (memoryBytes: UInt64, cpuPercent: Double, processCount: Int, nextCPUNs: [pid_t: UInt64]) {
        var targetPIDs: Set<pid_t> = []

        if let rootPID, rootPID > 0 {
            targetPIDs = collectDescendantPIDs(rootPID: rootPID)
        } else if includeWebContentChildren {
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
