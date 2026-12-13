import AppKit
import HakuCore
import SwiftUI

@MainActor
private final class UninstallDialogModel: ObservableObject {
    @Published var pendingTarget: ResolvedRuntime?
    @Published var confirmingPrefixReset: Bool = false
}

struct RuntimeManagerView: View {
    @Environment(AppState.self) private var appState
    @StateObject private var dialogModel = UninstallDialogModel()

    private var tier1Runtimes: [ResolvedRuntime] {
        appState.resolvedRuntimes.filter { $0.descriptor.id.tier == .tier1Native }
    }

    private var tier2Runtimes: [ResolvedRuntime] {
        appState.resolvedRuntimes.filter { $0.descriptor.id.tier == .tier2Modular }
    }

    private var tier3Runtimes: [ResolvedRuntime] {
        appState.resolvedRuntimes.filter { $0.descriptor.id.tier == .tier3Windows }
    }

    private var installedExternalCount: Int {
        appState.resolvedRuntimes.filter { !$0.descriptor.isBuiltIn && $0.isAvailable }.count
    }

    private var totalExternalCount: Int {
        appState.resolvedRuntimes.filter { !$0.descriptor.isBuiltIn }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // LocalOCR-style Governance Summary & Action Bar
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text("Runtime Governance")
                            .font(.headline.weight(.semibold))

                        Text("\(installedExternalCount) / \(totalExternalCount) Installed · \(RuntimeStorageManager.formatBytes(appState.totalManagedRuntimeBytes)) Managed")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)

                        let updates = appState.updateChecker.availableUpdateCount
                        if updates > 0 {
                            Text("\(updates) Update(s)")
                                .font(.system(size: 10, weight: .bold))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Color.orange.opacity(0.22), in: Capsule())
                                .foregroundStyle(.orange)
                        }
                    }

                    Text("External GPL/LGPL engines install into ~/Library/Application Support/HakuPlay/Runtimes/ and run as isolated child processes.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)

                    HStack(spacing: 8) {
                        Text("HakuPlay v\(appState.appUpdateChecker.currentVersion)")
                            .font(.caption2.monospaced())
                            .foregroundStyle(.tertiary)

                        switch appState.appUpdateChecker.status {
                        case .idle:
                            Button("Check App Release") {
                                Task { await appState.checkForAppUpdate() }
                            }
                            .buttonStyle(.link)
                            .font(.caption2)
                        case .checking:
                            Text("Checking GitHub releases...")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        case .upToDate(let current):
                            Text("Up to date (v\(current))")
                                .font(.caption2)
                                .foregroundStyle(.green)
                        case .updateAvailable(_, let latest, let url):
                            Link("Download v\(latest) ↗", destination: url)
                                .font(.caption2.weight(.semibold))
                        case .failed:
                            Button("Retry App Update Check") {
                                Task { await appState.checkForAppUpdate() }
                            }
                            .buttonStyle(.link)
                            .font(.caption2)
                        }
                    }
                }

                Spacer(minLength: 8)

                Button {
                    Task { await appState.checkForRuntimeUpdates() }
                } label: {
                    if appState.updateChecker.isChecking {
                        HStack(spacing: 6) {
                            ProgressView().controlSize(.mini)
                            Text("Checking...")
                        }
                    } else {
                        Label("Check Updates", systemImage: "arrow.triangle.2.circlepath")
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(appState.updateChecker.isChecking)

                Button("Open Folder") {
                    appState.openRuntimesFolder()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("Install Log") {
                    appState.openInstallLog()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("Rescan") {
                    Task { await appState.refreshRuntimes(forceRecalculateSizes: true) }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)

            Divider().opacity(0.45)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if !tier1Runtimes.isEmpty {
                        RuntimeTierSection(
                            title: "Tier 1 · Built-in & Native Interpreters",
                            runtimes: tier1Runtimes,
                            onRequestUninstall: { dialogModel.pendingTarget = $0 }
                        )
                    }
                    if !tier2Runtimes.isEmpty {
                        RuntimeTierSection(
                            title: "Tier 2 · Modular On-Demand Runtimes",
                            runtimes: tier2Runtimes,
                            onRequestUninstall: { dialogModel.pendingTarget = $0 }
                        )
                    }
                    if !tier3Runtimes.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            RuntimeTierSection(
                                title: "Tier 3 · Windows Compatibility Layer (Micro-Wine)",
                                runtimes: tier3Runtimes,
                                onRequestUninstall: { dialogModel.pendingTarget = $0 }
                            )
                            MicroWineContainerCard(onRequestPrefixReset: {
                                dialogModel.confirmingPrefixReset = true
                            })
                        }
                    }
                }
                .padding(20)
                .padding(.bottom, 48)
            }
        }
        .confirmationDialog(
            "Reset Default Micro-Wine Prefix?",
            isPresented: Binding(
                get: { dialogModel.confirmingPrefixReset },
                set: { if !$0 { dialogModel.confirmingPrefixReset = false } }
            ),
            titleVisibility: .visible
        ) {
            Button("Reset Prefix", role: .destructive) {
                Task {
                    await appState.resetDefaultWinePrefix()
                    dialogModel.confirmingPrefixReset = false
                }
            }
            Button("Cancel", role: .cancel) {
                dialogModel.confirmingPrefixReset = false
            }
        } message: {
            Text("Deletes the shared Wine container (~Library/Application Support/HakuPlay/WinePrefixes/default) and stops wineserver. Your imported game folders are untouched.")
        }
        .confirmationDialog(
            "Uninstall \(dialogModel.pendingTarget?.descriptor.name ?? "Runtime")?",
            isPresented: Binding(
                get: { dialogModel.pendingTarget != nil },
                set: { if !$0 { dialogModel.pendingTarget = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let target = dialogModel.pendingTarget {
                Button("Move to Trash (\(RuntimeStorageManager.formatBytes(target.diskSizeBytes)))") {
                    Task {
                        await appState.uninstallRuntime(target.descriptor.id, moveToTrash: true)
                        dialogModel.pendingTarget = nil
                    }
                }
                Button("Delete Permanently", role: .destructive) {
                    Task {
                        await appState.uninstallRuntime(target.descriptor.id, moveToTrash: false)
                        dialogModel.pendingTarget = nil
                    }
                }
                Button("Cancel", role: .cancel) {
                    dialogModel.pendingTarget = nil
                }
            }
        } message: {
            if let target = dialogModel.pendingTarget {
                Text("This removes HakuPlay's managed copy at ~/Library/Application Support/HakuPlay/Runtimes/\(target.descriptor.id.rawValue)/ and reclaims \(RuntimeStorageManager.formatBytes(target.diskSizeBytes)). Game files and saves are untouched.")
            }
        }
    }
}

private struct RuntimeTierSection: View {
    let title: String
    let runtimes: [ResolvedRuntime]
    let onRequestUninstall: (ResolvedRuntime) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
                .padding(.leading, 2)

            ForEach(runtimes, id: \.descriptor.id) { resolved in
                RuntimeRowCard(resolved: resolved, onRequestUninstall: { onRequestUninstall(resolved) })
            }
        }
    }
}

private struct RuntimeRowCard: View {
    @Environment(AppState.self) private var appState
    let resolved: ResolvedRuntime
    let onRequestUninstall: () -> Void

    var body: some View {
        let desc = resolved.descriptor
        let installState = appState.installManager.state(for: desc.id)
        let updateStatus = appState.updateChecker.status(for: desc.id)
        let canAutoInstall = RuntimeInstallCatalog.canAutoInstall(desc.id)

        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 7) {
                        Text(desc.name)
                            .font(.headline)
                        Text(desc.license)
                            .font(.system(size: 10, weight: .semibold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Color.primary.opacity(0.08), in: Capsule())
                        if desc.appleSiliconNative {
                            Text("ARM64")
                                .font(.system(size: 10, weight: .bold))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Color.blue.opacity(0.18), in: Capsule())
                                .foregroundStyle(.blue)
                        }
                        if desc.intelSupported {
                            Text("Intel")
                                .font(.system(size: 10, weight: .bold))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Color.purple.opacity(0.18), in: Capsule())
                                .foregroundStyle(.purple)
                        }
                        if let ver = resolved.installedVersion, resolved.isAvailable, !desc.isBuiltIn {
                            Text(ver)
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Color.green.opacity(0.18), in: Capsule())
                                .foregroundStyle(.green)
                        }
                        if resolved.diskSizeBytes > 0 {
                            Text(RuntimeStorageManager.formatBytes(resolved.diskSizeBytes))
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }

                    Text(desc.description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(resolved.isAvailable ? Color.green : Color.orange)
                            .frame(width: 7, height: 7)
                        Text(resolved.sourceDescription)
                            .font(.caption.weight(.semibold))
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Color.primary.opacity(0.06), in: Capsule())

                    updateBadge(for: updateStatus)
                }
            }

            if let exe = resolved.executableURL {
                Text(exe.path)
                    .font(.caption2.monospaced())
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            switch installState {
            case .fetchingMetadata:
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Resolving latest macOS build...")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            case .downloading(let progress, let detail):
                VStack(alignment: .leading, spacing: 4) {
                    ProgressView(value: progress)
                        .progressViewStyle(.linear)
                    Text("Downloading \(detail)...")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            case .extracting:
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Extracting runtime & clearing macOS quarantine...")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            case .failed(let message):
                HStack(spacing: 8) {
                    Text("Install error: \(message)")
                        .font(.caption)
                        .foregroundStyle(.red)
                    Button("View Log") {
                        appState.openInstallLog()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
            case .idle, .installed:
                EmptyView()
            }

            if !desc.isBuiltIn {
                HStack(spacing: 8) {
                    if canAutoInstall {
                        if installState.isInProgress {
                            Button("Cancel") {
                                appState.cancelRuntimeInstall(desc.id)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .tint(.red)
                        } else if case .updateAvailable(_, let latest) = updateStatus {
                            Button {
                                appState.installRuntime(desc.id)
                            } label: {
                                Label("Update to \(latest)", systemImage: "arrow.up.circle.fill")
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        } else {
                            Button {
                                appState.installRuntime(desc.id)
                            } label: {
                                Label(
                                    resolved.isAvailable ? "Reinstall Latest" : "One-Click Install",
                                    systemImage: "arrow.down.circle.fill"
                                )
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        }
                    }

                    Button("Locate .app / Binary...") {
                        appState.locateRuntimeBinary(for: desc.id)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    if resolved.isAvailable {
                        Button {
                            appState.revealRuntimeInFinder(resolved)
                        } label: {
                            Label("Reveal in Finder", systemImage: "folder")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }

                    if resolved.isManagedByHakuPlay {
                        Button(role: .destructive) {
                            onRequestUninstall()
                        } label: {
                            Label("Uninstall", systemImage: "trash")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .tint(.red)
                    }

                    if resolved.sourceDescription == "Custom Path" {
                        Button("Clear Custom Path") {
                            appState.clearRuntimeBinary(for: desc.id)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }

                    Spacer()

                    if let releaseURL = URL(string: desc.releasesURL), !desc.releasesURL.isEmpty {
                        Link("Official Releases ↗", destination: releaseURL)
                            .font(.caption)
                    }
                }
            }
        }
        .padding(14)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func updateBadge(for status: RuntimeUpdateStatus) -> some View {
        switch status {
        case .unknown:
            EmptyView()
        case .checking:
            HStack(spacing: 4) {
                ProgressView().controlSize(.mini)
                Text("Checking...")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        case .upToDate(let latest):
            Text("Latest: \(latest)")
                .font(.caption2)
                .foregroundStyle(.green)
        case .updateAvailable(_, let latest):
            Text("Update available: \(latest)")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.orange)
        case .notInstalled(let latest):
            Text("Available: \(latest)")
                .font(.caption2)
                .foregroundStyle(.secondary)
        case .failed(let msg):
            Button {
                Task { await appState.checkSingleRuntimeUpdate(for: resolved.descriptor.id) }
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 9, weight: .bold))
                    Text("Check failed · Retry")
                        .font(.caption2.weight(.medium))
                }
                .foregroundStyle(.red)
            }
            .buttonStyle(.plain)
            .help("\(msg)\nClick to retry checking this runtime.")
        }
    }
}

private struct MicroWineContainerCard: View {
    @Environment(AppState.self) private var appState
    let onRequestPrefixReset: () -> Void

    private var wineInstalled: Bool {
        appState.resolvedRuntime(for: .microWine)?.isAvailable ?? false
    }

    var body: some View {
        let wineStatus = appState.microWineStatus
        let hw = appState.hardwareProfile
        let dxmtState = appState.dxmtInstallState

        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "shippingbox.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                Text("Micro-Wine Container & DXMT Tools")
                    .font(.subheadline.weight(.semibold))

                Spacer()

                if wineInstalled {
                    let has32on64 = wineStatus.hasWine32on64
                    if wineStatus.wineRuntimeBroken {
                        Text("Missing dylibs · Reinstall Required")
                            .font(.system(size: 10, weight: .bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.red.opacity(0.20), in: Capsule())
                            .foregroundStyle(.red)
                        Button("Repair / Reinstall") {
                            appState.installRuntime(.microWine)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.mini)
                    } else {
                        Text(has32on64 ? "CrossOver wine32on64" : "Wine WoW64 (Upgrade Available)")
                            .font(.system(size: 10, weight: .bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background((has32on64 ? Color.green : Color.orange).opacity(0.18), in: Capsule())
                            .foregroundStyle(has32on64 ? .green : .orange)
                    }
                }

                if hw.isAppleSilicon {
                    Text(hw.isRosettaInstalled ? "Rosetta 2 Ready" : "Install Rosetta 2")
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background((hw.isRosettaInstalled ? Color.green : Color.orange).opacity(0.18), in: Capsule())
                        .foregroundStyle(hw.isRosettaInstalled ? .green : .orange)
                } else {
                    Text("Native x86_64")
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.purple.opacity(0.18), in: Capsule())
                        .foregroundStyle(.purple)
                }
            }

            Divider().opacity(0.35)

            // DXMT Metal Translation Layer Row
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("DXMT (Direct3D 10/11 → Metal)")
                            .font(.caption.weight(.semibold))
                        if wineStatus.dxmtInstalled, let ver = wineStatus.dxmtVersion {
                            Text(ver)
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(Color.green.opacity(0.18), in: Capsule())
                                .foregroundStyle(.green)
                        }
                        if wineStatus.dxmtBytes > 0 {
                            Text(RuntimeStorageManager.formatBytes(wineStatus.dxmtBytes))
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                    Text("Recommended companion for modern Unity & Direct3D 11 visual novels on Apple Silicon.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if dxmtState.isInProgress {
                    Button("Cancel") {
                        appState.cancelDXMTInstall()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .tint(.red)
                } else {
                    Button {
                        appState.installDXMT()
                    } label: {
                        Label(wineStatus.dxmtInstalled ? "Reinstall DXMT" : "Install DXMT", systemImage: "arrow.down.circle.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)

                    if wineStatus.dxmtInstalled {
                        Button(role: .destructive) {
                            Task { await appState.uninstallDXMT(moveToTrash: true) }
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .tint(.red)
                        .help("Remove managed DXMT package")
                    }
                }
            }

            switch dxmtState {
            case .fetchingMetadata:
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini)
                    Text("Resolving latest DXMT release...")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            case .downloading(let progress, let detail):
                VStack(alignment: .leading, spacing: 3) {
                    ProgressView(value: progress).progressViewStyle(.linear)
                    Text("Downloading DXMT: \(detail)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            case .extracting:
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini)
                    Text("Extracting DXMT...")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            case .failed(let msg):
                Text("DXMT error: \(msg)")
                    .font(.caption2)
                    .foregroundStyle(.red)
            case .idle, .installed:
                EmptyView()
            }

            Divider().opacity(0.35)

            // Wine Prefix Governance Row
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text("Default Container Prefix")
                                .font(.caption.weight(.semibold))
                            let prefixBadgeText: String = {
                                if !wineStatus.defaultPrefixReady { return "Not Initialized" }
                                return wineStatus.defaultPrefixNeedsUpgrade ? "CJK Font Update Ready" : "Initialized (CJK Fonts Ready)"
                            }()
                            let prefixBadgeColor: Color = {
                                if !wineStatus.defaultPrefixReady { return .secondary }
                                return wineStatus.defaultPrefixNeedsUpgrade ? .orange : .green
                            }()
                            Text(prefixBadgeText)
                                .font(.system(size: 10, weight: .semibold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(prefixBadgeColor.opacity(0.18), in: Capsule())
                                .foregroundStyle(prefixBadgeColor)
                        }
                        Text("\(wineStatus.prefixCount) prefix(es) · \(RuntimeStorageManager.formatBytes(wineStatus.totalPrefixBytes)) on disk")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                HStack(spacing: 8) {
                    Button {
                        Task { await appState.initializeDefaultWinePrefix() }
                    } label: {
                        Label(wineStatus.defaultPrefixReady ? "Re-verify Prefix" : "Init Prefix", systemImage: "wrench.and.screwdriver")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(!wineInstalled || appState.isBusy)

                    Button("Winecfg") {
                        appState.openWineConfig()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(!wineInstalled)

                    Button("Open C: Drive") {
                        appState.openWinePrefixDriveC()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button("Kill Wineserver") {
                        appState.killWineServer()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(!wineInstalled)

                    Spacer()

                    if wineStatus.defaultPrefixReady {
                        Button("Reset Prefix", role: .destructive) {
                            onRequestPrefixReset()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .tint(.red)
                    }
                }
            }
        }
        .padding(14)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }
}
