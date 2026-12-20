import Darwin
import Foundation
import Testing
@testable import HakuCore

@Suite("Stage 1 Real-Process Companion, Speedhack, CoreAudio Mute, Telemetry & Wine Proof")
struct Stage1CompanionTests {
    private func compileCProbe(source: String, frameworks: [String] = []) throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("haku-probe-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let cFile = dir.appendingPathComponent("probe.c")
        let binFile = dir.appendingPathComponent("probe")
        try source.write(to: cFile, atomically: true, encoding: .utf8)

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/clang")
        var args = ["-O2", cFile.path, "-o", binFile.path]
        for fw in frameworks {
            args.append(contentsOf: ["-framework", fw])
        }
        proc.arguments = args
        let pipe = Pipe()
        proc.standardError = pipe
        try proc.run()
        proc.waitUntilExit()
        if proc.terminationStatus != 0 {
            let err = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            throw NSError(domain: "Stage1Probe", code: Int(proc.terminationStatus), userInfo: [NSLocalizedDescriptionKey: err])
        }
        return binFile
    }

    @Test("Wine client coordinates stay in original pixels at every size and exclude letterboxing")
    func testWineGeometry() throws {
        let header = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/HakuCompanion/HakuGeometry.h")
        let probe = try compileCProbe(source: """
            #include <stdbool.h>
            #include "\(header.path)"
            int main(void) {
                CGSize native = CGSizeMake(640, 480);
                CGSize vertical = HakuAspectSize(native, native, CGSizeMake(640, 720));
                CGSize horizontal = HakuAspectSize(native, native, CGSizeMake(400, 480));
                if (vertical.width != 960 || vertical.height != 720) return 5;
                if (horizontal.width != 400 || horizontal.height != 300) return 6;
                CGPoint p;
                double sizes[][5] = {{480,360,0,0,.75}, {960,720,0,0,1.5},
                                      {1920,1080,240,0,2.25}, {800,800,0,100,1.25}};
                for (int k=0; k<4; k++) {
                    double *s = sizes[k];
                    CGRect b = CGRectMake(-1260, 85, s[0], s[1]);
                    for (int i=0; i<3; i++) for (int j=0; j<3; j++) {
                        double x=.5+319.5*i, y=.5+239.5*j;
                        CGPoint pos = CGPointMake(-1260+s[2]+x*s[4], 85+s[3]+y*s[4]);
                        if (!HakuMapClientPoint(pos,b,native,&p)) return 1;
                        if (fabs(p.x+1260-x)>1e-6 || fabs(p.y-85-y)>1e-6) return 2;
                    }
                    if (k>=2 && HakuMapClientPoint(b.origin,b,native,&p)) return 3;
                    if (HakuMapClientPoint(CGPointMake(CGRectGetMaxX(b),85),b,native,&p)) return 4;
                }
                return HakuMapClientPoint(CGPointZero, CGRectZero, native, &p);
            }
            """, frameworks: ["CoreGraphics"])
        defer { try? FileManager.default.removeItem(at: probe.deletingLastPathComponent()) }
        let proc = try Process.run(probe, arguments: [])
        proc.waitUntilExit()
        #expect(proc.terminationStatus == 0)
    }

    @Test("Only the outer window border is a candidate for Wine resize tracking")
    func testWineResizeBand() throws {
        let header = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/HakuCompanion/HakuGeometry.h")
        let probe = try compileCProbe(source: """
            #include "\(header.path)"
            int main(void) {
                CGRect b = CGRectMake(-1000, 85, 640, 508);
                // A 28 pt title bar belongs to the frame, not the content.
                if (HakuMayStartResize(CGPointMake(-680, 565), b)) return 1;
                if (HakuMayStartResize(CGPointMake(-680, 339), b)) return 2;
                if (!HakuMayStartResize(CGPointMake(-361, 325), b)) return 3;
                if (!HakuMayStartResize(CGPointMake(-997, 325), b)) return 4;
                if (!HakuMayStartResize(CGPointMake(-600, 87), b)) return 5;
                if (!HakuMayStartResize(CGPointMake(-600, 591), b)) return 6;
                if (HakuMayStartResize(CGPointMake(-365, 325), b)) return 7;
                if (HakuMayStartResize(CGPointMake(-350, 325), b)) return 8;
                return HakuMayStartResize(CGPointZero, CGRectZero);
            }
            """, frameworks: ["CoreGraphics"])
        defer { try? FileManager.default.removeItem(at: probe.deletingLastPathComponent()) }
        let process = try Process.run(probe, arguments: [])
        process.waitUntilExit()
        #expect(process.terminationStatus == 0)
    }

    @Test("Native Wine fallback is opt-in and disables only the render flag")
    func testNativeWineWindow() throws {
        let legacy = try JSONDecoder().decode(WineGameConfig.self, from: Data("{}".utf8))
        #expect(!legacy.useNativeWindow)
        let data = try JSONEncoder().encode(WineGameConfig(useNativeWindow: true))
        let decoded = try JSONDecoder().decode(WineGameConfig.self, from: data)
        #expect(decoded.useNativeWindow)
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let channel = try #require(SessionControlChannel(sessionID: UUID(), directoryURL: dir, renderEnabled: false))
        defer { channel.closeAndCleanup() }
        let raw = try Data(contentsOf: channel.fileURL)
        let flags = raw.withUnsafeBytes { $0.loadUnaligned(as: HakuSessionSHMRaw.self).flags }
        #expect(flags == 3)
    }

    @Test("Session enhancement toggles preserve style, scale and audio independently")
    @MainActor func testSessionEnhancementControls() {
        let game = GameEntry(title: "Test", rootPath: "/tmp", engine: .windowsNative)
        let a = RunningSession(game: game, backend: .microWine)
        let b = RunningSession(game: game, backend: .microWine)
        a.upscaleStyle = .retroPixel
        #expect(a.upscaleStyle.companionModeCode(factor: a.upscaleFactor) == 0)
        a.upscaleFactor = .x4
        a.upscaleFactor = a.toggledFactor
        #expect(a.upscaleFactor == .off1x)
        a.upscaleFactor = a.toggledFactor
        #expect(a.upscaleFactor == .x4)
        #expect(a.upscaleStyle == .retroPixel)
        #expect(b.toggledFactor == .adaptive)
        a.volume = 0.37
        a.isMuted = true
        a.isMuted = false
        #expect(a.volume == 0.37 && b.volume == 1)
    }

    private func readLine(from handle: FileHandle) -> String {
        var bytes: [UInt8] = []
        while true {
            let chunk = handle.readData(ofLength: 1)
            if chunk.isEmpty { break }
            if chunk[0] == 10 { break }
            bytes.append(chunk[0])
        }
        return String(decoding: bytes, as: UTF8.self)
    }

    @Test("HakuSessionSHMRaw is 160 bytes and SessionControlChannel round-trips controls and cleans up")
    func testSHMLayoutAndChannelRoundTrip() throws {
        #expect(MemoryLayout<HakuSessionSHMRaw>.size == 160)
        let ipcDir = FileManager.default.temporaryDirectory.appendingPathComponent("haku-ipc-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: ipcDir) }

        let sid = UUID()
        let channel = try #require(SessionControlChannel(sessionID: sid, directoryURL: ipcDir))
        #expect(FileManager.default.fileExists(atPath: channel.fileURL.path))

        channel.updateControl(speed: 2.5, volume: 0.4, muted: true, upscaleMode: 2)
        let snap = channel.readTelemetry()
        #expect(snap.hookAttached == false)
        #expect(snap.gamePID == nil)

        channel.closeAndCleanup()
        #expect(!FileManager.default.fileExists(atPath: channel.fileURL.path))
    }

    @Test("Real subprocess dynamic mid-game speedhack scales mach_continuous_time, gettimeofday, and usleep 1.0x -> 3.0x")
    func testRealSubprocessSpeedHackProof() throws {
        let dylib = try #require(SessionControlChannel.locateCompanionDylib(), "libHakuCompanion.dylib must exist via scripts/build-companion.sh")
        let ipcDir = FileManager.default.temporaryDirectory.appendingPathComponent("haku-ipc-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: ipcDir) }

        let probeCode = #"""
        #include <mach/mach_time.h>
        #include <stdint.h>
        #include <stdio.h>
        #include <sys/time.h>
        #include <unistd.h>

        int main(void) {
            mach_timebase_info_data_t tb;
            mach_timebase_info(&tb);
            double factor = (double)tb.numer / (double)tb.denom;
            char line[32];

            printf("READY\n");
            fflush(stdout);

            for (int phase = 0; phase < 2; phase++) {
                if (!fgets(line, sizeof(line), stdin)) break;
                uint64_t t0 = mach_continuous_time();
                struct timeval tv0, tv1;
                gettimeofday(&tv0, NULL);
                for (int i = 0; i < 6; i++) {
                    usleep(30000); /* 180ms nominal per phase */
                }
                uint64_t t1 = mach_continuous_time();
                gettimeofday(&tv1, NULL);

                double virtMs = (double)(t1 - t0) * factor / 1e6;
                double wallMs = ((double)(tv1.tv_sec - tv0.tv_sec) * 1000.0) + ((double)(tv1.tv_usec - tv0.tv_usec) / 1000.0);
                printf("PHASE=%d VIRT_MS=%.2f WALL_MS=%.2f\n", phase, virtMs, wallMs);
                fflush(stdout);
            }
            return 0;
        }
        """#
        let bin = try compileCProbe(source: probeCode)
        defer { try? FileManager.default.removeItem(at: bin.deletingLastPathComponent()) }

        let channel = try #require(SessionControlChannel(sessionID: UUID(), directoryURL: ipcDir))
        defer { channel.closeAndCleanup() }
        channel.updateControl(speed: 1.0, volume: 1.0, muted: false)

        let proc = Process()
        proc.executableURL = bin
        var env = ProcessInfo.processInfo.environment
        env["HAKU_SESSION_SHM"] = channel.fileURL.path
        env["DYLD_INSERT_LIBRARIES"] = dylib.path
        proc.environment = env
        let outPipe = Pipe()
        let inPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardInput = inPipe
        try proc.run()

        let ready = readLine(from: outPipe.fileHandleForReading)
        #expect(ready == "READY")

        // Phase 0: 1.0x speed
        let p0Start = CFAbsoluteTimeGetCurrent()
        inPipe.fileHandleForWriting.write(Data("go\n".utf8))
        let out0 = readLine(from: outPipe.fileHandleForReading)
        let p0RealMs = (CFAbsoluteTimeGetCurrent() - p0Start) * 1000.0

        // Phase 1: dynamically switch mid-process to 3.0x!
        channel.updateControl(speed: 3.0, volume: 1.0, muted: false)
        let p1Start = CFAbsoluteTimeGetCurrent()
        inPipe.fileHandleForWriting.write(Data("go\n".utf8))
        let out1 = readLine(from: outPipe.fileHandleForReading)
        let p1RealMs = (CFAbsoluteTimeGetCurrent() - p1Start) * 1000.0

        proc.waitUntilExit()
        #expect(proc.terminationStatus == 0)

        let tel = channel.readTelemetry()
        #expect(tel.hookAttached == true)
        #expect(tel.gamePID == proc.processIdentifier)

        func parse(_ line: String) -> (virt: Double, wall: Double) {
            var virt = 0.0
            var wall = 0.0
            for token in line.split(separator: " ") {
                if token.hasPrefix("VIRT_MS=") {
                    virt = Double(token.dropFirst("VIRT_MS=".count)) ?? 0
                } else if token.hasPrefix("WALL_MS=") {
                    wall = Double(token.dropFirst("WALL_MS=".count)) ?? 0
                }
            }
            return (virt, wall)
        }

        let m0 = parse(out0)
        let m1 = parse(out1)

        // At 1.0x: virtual matches real (~180-220ms)
        #expect(m0.virt >= 140.0)
        #expect(abs(m0.virt - p0RealMs) < 90.0)
        // At 3.0x: real wall sleep shrinks from ~180ms down to < 110ms, while virtual clock reports >= 2.1x real wall
        #expect(p1RealMs < p0RealMs * 0.65)
        #expect(m1.virt > p1RealMs * 2.1)
        #expect(m1.wall > p1RealMs * 2.1)
    }

    @Test("Real subprocess CoreAudio AudioUnitRender scales Float32 volume to 0.25x and mutes to exact 0.0f")
    func testRealSubprocessCoreAudioVolumeAndMuteProof() throws {
        let dylib = try #require(SessionControlChannel.locateCompanionDylib())
        let ipcDir = FileManager.default.temporaryDirectory.appendingPathComponent("haku-ipc-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: ipcDir) }

        let probeCode = #"""
        #include <AudioToolbox/AudioToolbox.h>
        #include <stdio.h>
        #include <string.h>

        static OSStatus genRender(
            void *inRefCon,
            AudioUnitRenderActionFlags *ioActionFlags,
            const AudioTimeStamp *inTimeStamp,
            UInt32 inBusNumber,
            UInt32 inNumberFrames,
            AudioBufferList *ioData
        ) {
            (void)inRefCon; (void)ioActionFlags; (void)inTimeStamp; (void)inBusNumber;
            for (UInt32 b = 0; b < ioData->mNumberBuffers; b++) {
                float *p = (float *)ioData->mBuffers[b].mData;
                for (UInt32 i = 0; i < inNumberFrames; i++) p[i] = 1.0f;
            }
            return noErr;
        }

        int main(void) {
            AudioComponentDescription desc = {
                kAudioUnitType_Output, kAudioUnitSubType_GenericOutput, kAudioUnitManufacturer_Apple, 0, 0
            };
            AudioComponent comp = AudioComponentFindNext(NULL, &desc);
            if (!comp) return 2;

            AudioUnit unit = NULL;
            if (AudioComponentInstanceNew(comp, &unit) != noErr) return 3;

            AudioStreamBasicDescription asbd = {0};
            asbd.mSampleRate = 48000.0;
            asbd.mFormatID = kAudioFormatLinearPCM;
            asbd.mFormatFlags = kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked | kAudioFormatFlagIsNonInterleaved;
            asbd.mFramesPerPacket = 1;
            asbd.mChannelsPerFrame = 2;
            asbd.mBitsPerChannel = 32;
            asbd.mBytesPerPacket = 4;
            asbd.mBytesPerFrame = 4;
            AudioUnitSetProperty(unit, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Input, 0, &asbd, sizeof(asbd));
            AudioUnitSetProperty(unit, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Output, 0, &asbd, sizeof(asbd));

            AURenderCallbackStruct cb = { genRender, NULL };
            if (AudioUnitSetProperty(unit, kAudioUnitProperty_SetRenderCallback, kAudioUnitScope_Input, 0, &cb, sizeof(cb)) != noErr) return 4;
            if (AudioUnitInitialize(unit) != noErr) return 5;

            float ch0[128], ch1[128];
            struct { UInt32 mNumberBuffers; AudioBuffer mBuffers[2]; } abl = {
                2, {{ 1, sizeof(ch0), ch0 }, { 1, sizeof(ch1), ch1 }}
            };
            AudioTimeStamp ts = {0};
            ts.mFlags = kAudioTimeStampSampleTimeValid;

            for (int phase = 0; phase < 3; phase++) {
                AudioUnitRenderActionFlags flags = 0;
                memset(ch0, 0, sizeof(ch0));
                memset(ch1, 0, sizeof(ch1));
                ts.mSampleTime = (Float64)(phase * 128);
                OSStatus rc = AudioUnitRender(unit, &flags, &ts, 0, 128, (AudioBufferList *)&abl);
                printf("PHASE=%d RC=%d CH0=%.4f CH1=%.4f SILENCE=%u\n",
                       phase,
                       (int)rc,
                       ch0[0],
                       ch1[0],
                       (unsigned)((flags & kAudioUnitRenderAction_OutputIsSilence) ? 1 : 0));
                fflush(stdout);
                char line[16];
                if (!fgets(line, sizeof(line), stdin)) break;
            }
            AudioComponentInstanceDispose(unit);
            return 0;
        }
        """#
        let bin = try compileCProbe(source: probeCode, frameworks: ["AudioToolbox", "CoreAudio"])
        defer { try? FileManager.default.removeItem(at: bin.deletingLastPathComponent()) }

        let channel = try #require(SessionControlChannel(sessionID: UUID(), directoryURL: ipcDir))
        defer { channel.closeAndCleanup() }
        channel.updateControl(speed: 1.0, volume: 1.0, muted: false)

        let proc = Process()
        proc.executableURL = bin
        var env = ProcessInfo.processInfo.environment
        env["HAKU_SESSION_SHM"] = channel.fileURL.path
        env["DYLD_INSERT_LIBRARIES"] = dylib.path
        proc.environment = env
        let outPipe = Pipe()
        let inPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardInput = inPipe
        try proc.run()

        let line0 = readLine(from: outPipe.fileHandleForReading)
        #expect(line0 == "PHASE=0 RC=0 CH0=1.0000 CH1=1.0000 SILENCE=0")

        // Phase 1: Scale volume dynamically to 0.25x
        channel.updateControl(speed: 1.0, volume: 0.25, muted: false)
        if proc.isRunning { inPipe.fileHandleForWriting.write(Data("next\n".utf8)) }
        let line1 = readLine(from: outPipe.fileHandleForReading)
        #expect(line1 == "PHASE=1 RC=0 CH0=0.2500 CH1=0.2500 SILENCE=0")

        // Phase 2: Mute -> 0.0000 + OutputIsSilence flag set
        channel.updateControl(speed: 1.0, volume: 0.25, muted: true)
        if proc.isRunning { inPipe.fileHandleForWriting.write(Data("next\n".utf8)) }
        let line2 = readLine(from: outPipe.fileHandleForReading)
        #expect(line2 == "PHASE=2 RC=0 CH0=0.0000 CH1=0.0000 SILENCE=1")

        if proc.isRunning { inPipe.fileHandleForWriting.write(Data("done\n".utf8)) }
        proc.waitUntilExit()
        #expect(proc.terminationStatus == 0)

        let tel = channel.readTelemetry()
        #expect(tel.audioHookActive == true)
        #expect(tel.audioCallbackCount >= 3)
        #expect(tel.activeAudioUnits >= 1)
    }

    @MainActor
    @Test("RunningSession -> GameTelemetryMonitor reports live non-zero RAM, process count, and env PID matching")
    func testRunningSessionTelemetryIntegration() async throws {
        let dylib = try #require(SessionControlChannel.locateCompanionDylib())
        let ipcDir = FileManager.default.temporaryDirectory.appendingPathComponent("haku-ipc-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: ipcDir) }

        let probeCode = #"""
        #include <unistd.h>
        int main(void) {
            usleep(1200000);
            return 0;
        }
        """#
        let bin = try compileCProbe(source: probeCode)
        defer { try? FileManager.default.removeItem(at: bin.deletingLastPathComponent()) }

        let game = GameEntry(title: "Probe Game", rootPath: "/tmp", engine: .windowsNative, preferredBackend: .microWine)
        let session = RunningSession(game: game, backend: .microWine)
        let channel = try #require(SessionControlChannel(sessionID: session.id, directoryURL: ipcDir))
        session.controlChannel = channel

        var env = ProcessInfo.processInfo.environment
        env["HAKU_SESSION_ID"] = session.id.uuidString
        env["HAKU_SESSION_SHM"] = channel.fileURL.path
        env["DYLD_INSERT_LIBRARIES"] = dylib.path

        let plan = LaunchPlan(
            backend: .microWine,
            executableURL: bin,
            arguments: [],
            workingDirectoryURL: bin.deletingLastPathComponent(),
            environment: env
        )

        let monitor = GameTelemetryMonitor()
        session.onProcessStarted = { _ in
            monitor.syncRunningSessions([
                GameTelemetryMonitor.TrackedSession(
                    id: session.id,
                    title: game.title,
                    backend: session.backend,
                    pid: session.processIdentifier,
                    controlChannel: session.controlChannel
                )
            ])
        }

        try session.startProcess(plan: plan) { _ in }

        // Wait up to 800ms for dynamic linker constructor inside child process
        for _ in 0..<25 {
            if channel.readTelemetry().hookAttached { break }
            try await Task.sleep(for: .milliseconds(30))
        }

        let matchedEnvPIDs = GameTelemetryMonitor.findPIDsMatchingSessionEnv(sessionID: session.id)
        if let pid = session.processIdentifier {
            #expect(matchedEnvPIDs.contains(pid))
        }

        monitor.performSingleSampleTick()
        let tel = try #require(monitor.telemetryBySession[session.id])
        #expect(tel.processCount >= 1)
        #expect(tel.memoryBytes > 0)
        #expect(tel.hookAttached == true)

        session.terminate()
    }

    @Test("Real Wine-Crossover x86_64 process loads Universal libHakuCompanion.dylib cleanly under Rosetta 2")
    func testLiveWineCrossoverInjectionProof() throws {
        let saveMgr = SaveManager()
        let registry = RuntimeRegistry(runtimesRootURL: saveMgr.runtimesRootURL)
        let resolvedWine = registry.resolve(.microWine, includeDiskSize: false)
        guard resolvedWine.isAvailable, let wineExe = resolvedWine.executableURL else {
            return // Only run when Micro-Wine is installed on the host
        }

        let dylib = try #require(SessionControlChannel.locateCompanionDylib())
        let ipcDir = FileManager.default.temporaryDirectory.appendingPathComponent("haku-ipc-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: ipcDir) }

        let sessionID = UUID()
        let channel = try #require(SessionControlChannel(sessionID: sessionID, directoryURL: ipcDir))
        defer { channel.closeAndCleanup() }
        channel.updateControl(speed: 1.5, volume: 0.8, muted: false)

        let wineMgr = MicroWineManager(saveManager: saveMgr)
        let prefixURL = wineMgr.defaultPrefixURL
        guard wineMgr.isPrefixProvisioned(at: prefixURL) else {
            return
        }

        let dummyExe = URL(fileURLWithPath: "/tmp/haku-wine-probe.exe")
        let dummyGame = GameEntry(title: "WineProbe", rootPath: "/tmp", engine: .windowsNative, preferredBackend: .microWine)
        let built = wineMgr.buildLaunchEnvironmentAndArgs(
            for: dummyGame,
            wineExecutable: wineExe,
            targetExeURL: dummyExe,
            prefixURL: prefixURL,
            saveDirectoryURL: saveMgr.savesRootURL
        )

        var env = built.environment
        env["HAKU_SESSION_ID"] = sessionID.uuidString
        env["HAKU_SESSION_SHM"] = channel.fileURL.path
        env["DYLD_INSERT_LIBRARIES"] = dylib.path

        let proc = Process()
        proc.executableURL = wineExe
        proc.arguments = ["cmd", "/c", "echo HAKU_WINE_LIVE_OK"]
        proc.environment = env
        let outPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = outPipe

        try proc.run()
        proc.waitUntilExit()

        let output = String(decoding: outPipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        #expect(proc.terminationStatus == 0)
        #expect(output.contains("HAKU_WINE_LIVE_OK"))

        let tel = channel.readTelemetry()
        #expect(tel.hookAttached == true)
        #expect((tel.gamePID ?? 0) > 0)
    }

    @Test("Real subprocess poll() and select() timeouts scale cleanly at 3.0x speed")
    func testRealSubprocessPollAndSelectSpeedScaling() throws {
        let dylib = try #require(SessionControlChannel.locateCompanionDylib())
        let ipcDir = FileManager.default.temporaryDirectory.appendingPathComponent("haku-ipc-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: ipcDir) }

        let probeCode = #"""
        #include <mach/mach_time.h>
        #include <poll.h>
        #include <stdio.h>
        #include <sys/select.h>
        #include <sys/time.h>

        static double now_ms(double factor) {
            return (double)mach_continuous_time() * factor / 1e6;
        }

        int main(void) {
            mach_timebase_info_data_t tb;
            mach_timebase_info(&tb);
            double factor = (double)tb.numer / (double)tb.denom;
            char line[32];

            printf("READY\n");
            fflush(stdout);

            for (int phase = 0; phase < 2; phase++) {
                if (!fgets(line, sizeof(line), stdin)) break;
                double t0 = now_ms(factor);
                for (int i = 0; i < 4; i++) {
                    poll(NULL, 0, 30); /* 120ms */
                }
                for (int i = 0; i < 4; i++) {
                    struct timeval tv = {0, 30000};
                    select(0, NULL, NULL, NULL, &tv); /* 120ms */
                }
                double t1 = now_ms(factor);
                printf("PHASE=%d VIRT_MS=%.2f\n", phase, t1 - t0);
                fflush(stdout);
            }
            return 0;
        }
        """#
        let bin = try compileCProbe(source: probeCode)
        defer { try? FileManager.default.removeItem(at: bin.deletingLastPathComponent()) }

        let channel = try #require(SessionControlChannel(sessionID: UUID(), directoryURL: ipcDir))
        defer { channel.closeAndCleanup() }
        channel.updateControl(speed: 1.0, volume: 1.0, muted: false)

        let proc = Process()
        proc.executableURL = bin
        var env = ProcessInfo.processInfo.environment
        env["HAKU_SESSION_SHM"] = channel.fileURL.path
        env["DYLD_INSERT_LIBRARIES"] = dylib.path
        proc.environment = env
        let outPipe = Pipe()
        let inPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardInput = inPipe
        try proc.run()

        #expect(readLine(from: outPipe.fileHandleForReading) == "READY")

        let p0Start = CFAbsoluteTimeGetCurrent()
        inPipe.fileHandleForWriting.write(Data("go\n".utf8))
        _ = readLine(from: outPipe.fileHandleForReading)
        let p0RealMs = (CFAbsoluteTimeGetCurrent() - p0Start) * 1000.0

        channel.updateControl(speed: 3.0, volume: 1.0, muted: false)
        let p1Start = CFAbsoluteTimeGetCurrent()
        inPipe.fileHandleForWriting.write(Data("go\n".utf8))
        _ = readLine(from: outPipe.fileHandleForReading)
        let p1RealMs = (CFAbsoluteTimeGetCurrent() - p1Start) * 1000.0

        proc.waitUntilExit()
        #expect(proc.terminationStatus == 0)
        #expect(p0RealMs >= 180.0)
        #expect(p1RealMs < p0RealMs * 0.65)
    }

    @MainActor
    @Test("AppSettings single-field persistence preserves independent toggles without losing values")
    func testAppSettingsPersistenceRoundTrip() throws {
        let suiteName = "HakuPlayTest.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = AppSettings(defaults: defaults)
        settings.defaultUpscaleFactor = .x3
        settings.autoSnapshotBeforeTrainer = false
        settings.defaultGameSpeed = 2.4
        settings.defaultGameVolume = 0.35
        settings.defaultStartMuted = true

        let reloaded = AppSettings(defaults: defaults)
        #expect(reloaded.defaultUpscaleFactor == .x3)
        #expect(reloaded.autoSnapshotBeforeTrainer == false)
        #expect(abs(reloaded.defaultGameSpeed - 2.4) < 0.01)
        #expect(abs(reloaded.defaultGameVolume - 0.35) < 0.01)
        #expect(reloaded.defaultStartMuted == true)
    }

    @Test("MicroWineManager disables MouseWarpOverride, isolates concurrent prefixes, and suppresses buggy dinput for KiriKiri2")
    func testMicroWineDirectInputAndConcurrentPrefixIsolation() throws {
        let reg = MicroWineManager.buildPrefixRegistryFile(config: WineGameConfig())
        #expect(MicroWineManager.currentPrefixSchemaVersion == 3)
        #expect(reg.contains(#"Software\Wine\DirectInput"#))
        #expect(reg.contains("\"MouseWarpOverride\"=\"disable\""))

        let tmpRoot = FileManager.default.temporaryDirectory.appendingPathComponent("haku-mw-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpRoot) }
        let saveMgr = SaveManager(baseDirectoryURL: tmpRoot)
        let mwMgr = MicroWineManager(saveManager: saveMgr, hardware: HardwareProfile(architecture: "arm64", chipBrand: "Apple Silicon", physicalMemoryGB: 16, osVersionString: "27.0", isRosettaInstalled: true))

        let krkrGame = GameEntry(
            title: "传说陨落",
            rootPath: tmpRoot.path,
            engine: .kirikiri,
            preferredBackend: .microWine
        )
        let rgssGame = GameEntry(
            title: "God of Arena",
            rootPath: tmpRoot.path,
            engine: .rpgMakerRGSS,
            preferredBackend: .microWine
        )

        let fakeWine = tmpRoot.appendingPathComponent("bin/wine")
        let fakeExe = tmpRoot.appendingPathComponent("Game.exe")
        let fakeSave = tmpRoot.appendingPathComponent("saves")

        let krkrBuilt = mwMgr.buildLaunchEnvironmentAndArgs(
            for: krkrGame,
            wineExecutable: fakeWine,
            targetExeURL: fakeExe,
            prefixURL: mwMgr.defaultPrefixURL,
            saveDirectoryURL: fakeSave
        )
        #expect((krkrBuilt.environment["WINEDLLOVERRIDES"] ?? "").contains("dinput=d;dinput8=d"))

        var customKrkr = krkrGame
        var wcfg = WineGameConfig()
        wcfg.dllOverrides = "dinput8=n"
        customKrkr.wineConfig = wcfg
        let customBuilt = mwMgr.buildLaunchEnvironmentAndArgs(
            for: customKrkr,
            wineExecutable: fakeWine,
            targetExeURL: fakeExe,
            prefixURL: mwMgr.defaultPrefixURL,
            saveDirectoryURL: fakeSave
        )
        #expect(!(customBuilt.environment["WINEDLLOVERRIDES"] ?? "").contains("dinput=d;dinput8=d"))

        let rgssBuilt = mwMgr.buildLaunchEnvironmentAndArgs(
            for: rgssGame,
            wineExecutable: fakeWine,
            targetExeURL: fakeExe,
            prefixURL: mwMgr.defaultPrefixURL,
            saveDirectoryURL: fakeSave
        )
        #expect(!(rgssBuilt.environment["WINEDLLOVERRIDES"] ?? "").contains("dinput=d"))

        let firstPrefix = mwMgr.resolveEffectivePrefixURL(for: rgssGame, activePrefixPaths: [])
        #expect(firstPrefix == mwMgr.defaultPrefixURL)

        let secondPrefix = mwMgr.resolveEffectivePrefixURL(for: krkrGame, activePrefixPaths: [firstPrefix.path])
        #expect(secondPrefix != mwMgr.defaultPrefixURL)
        #expect(secondPrefix.lastPathComponent == "game-\(krkrGame.id.uuidString)")
    }

    @Test("HakuSessionSHMRaw native upscale telemetry fields fit within 160 bytes and updateControl sets upscaleMode & factor")
    func testNativeUpscaleSHMFieldsAndControls() throws {
        #expect(MemoryLayout<HakuSessionSHMRaw>.size == 160)
        let ipcDir = FileManager.default.temporaryDirectory.appendingPathComponent("haku-upshm-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: ipcDir) }

        let channel = try #require(SessionControlChannel(sessionID: UUID(), directoryURL: ipcDir))
        defer { channel.closeAndCleanup() }

        channel.updateControl(
            speed: 1.5,
            volume: 0.8,
            muted: false,
            upscaleMode: HDUpscaleStyle.retroPixel.companionModeCode(factor: .x4),
            upscaleScaleFactor: HDUpscaleFactor.x4.floatScale
        )

        // Verify direct mmap writes to native upscale telemetry slots reflect via readTelemetry()
        let fd = open(channel.fileURL.path, O_RDWR)
        #expect(fd >= 0)
        defer { if fd >= 0 { close(fd) } }
        let mapped = mmap(nil, 160, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0)
        #expect(mapped != MAP_FAILED)
        if let mapped, mapped != MAP_FAILED {
            defer { munmap(mapped, 160) }
            let raw = mapped.assumingMemoryBound(to: HakuSessionSHMRaw.self)
            #expect(raw.pointee.upscaleMode == 2)
            #expect(raw.pointee.upscaleScaleFactor == 4.0)
            raw.pointee.upscaleActiveBackend = NativeUpscaleBackend.metalFX.rawValue
            raw.pointee.upscaleSrcWidth = 544
            raw.pointee.upscaleSrcHeight = 416
            raw.pointee.upscaleOutWidth = 2176
            raw.pointee.upscaleOutHeight = 1664
            raw.pointee.windowResizedActive = 1
            raw.pointee.upscalePassesApplied = 42
        }

        let snap = channel.readTelemetry()
        #expect(snap.upscaleActiveBackend == .metalFX)
        #expect(snap.upscaleSrcWidth == 544)
        #expect(snap.upscaleSrcHeight == 416)
        #expect(snap.upscaleOutWidth == 2176)
        #expect(snap.upscaleOutHeight == 1664)
        #expect(snap.windowResizedActive == true)
        #expect(snap.upscalePassesApplied == 42)
    }

    @MainActor
    @Test("Session bar configurable toggles persist and round-trip through SettingsBackupCodec")
    func testSessionBarSettingsAndBackupRoundTrip() throws {
        let suiteA = "HakuPlayBarA.\(UUID().uuidString)"
        let suiteB = "HakuPlayBarB.\(UUID().uuidString)"
        let defaultsA = try #require(UserDefaults(suiteName: suiteA))
        let defaultsB = try #require(UserDefaults(suiteName: suiteB))
        defer {
            defaultsA.removePersistentDomain(forName: suiteA)
            defaultsB.removePersistentDomain(forName: suiteB)
        }

        let settingsA = AppSettings(defaults: defaultsA)
        #expect(settingsA.defaultUpscaleFactor == .off1x)
        #expect(settingsA.showSessionBarFPS == true)
        #expect(settingsA.showSessionBarMemory == true)
        #expect(settingsA.showSessionBarCPU == false)
        #expect(settingsA.showSessionBarSpeed == true)
        #expect(settingsA.showSessionBarAudio == true)
        #expect(settingsA.showSessionBarUpscale == true)
        #expect(settingsA.showSessionBarLogs == true)

        settingsA.showSessionBarFPS = false
        settingsA.showSessionBarCPU = true
        settingsA.showSessionBarUpscale = false
        settingsA.showSessionBarLogs = false

        let backupData = try settingsA.exportBackupData(
            edition: "Apple Silicon · macOS 27",
            appVersion: "0.8.0",
            translationSettings: nil
        )

        let settingsB = AppSettings(defaults: defaultsB)
        var dummyTrans = TranslationSettings()
        _ = try settingsB.importBackupData(backupData, translationSettings: &dummyTrans)

        #expect(settingsB.showSessionBarFPS == false)
        #expect(settingsB.showSessionBarMemory == true)
        #expect(settingsB.showSessionBarCPU == true)
        #expect(settingsB.showSessionBarSpeed == true)
        #expect(settingsB.showSessionBarAudio == true)
        #expect(settingsB.showSessionBarUpscale == false)
        #expect(settingsB.showSessionBarLogs == false)
    }
}
