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
                        Text(appState.t("运行时治理中心", "Runtime Governance"))
                            .font(.headline.weight(.semibold))

                        Text("\(installedExternalCount) / \(totalExternalCount) \(appState.t("已安装", "Installed")) · \(RuntimeStorageManager.formatBytes(appState.totalManagedRuntimeBytes)) \(appState.t("已托管", "Managed"))")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)

                        let updates = appState.updateChecker.availableUpdateCount
                        if updates > 0 {
                            Text("\(updates) \(appState.t("个可更新", "Update(s)"))")
                                .font(.system(size: 10, weight: .bold))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Color.orange.opacity(0.22), in: Capsule())
                                .foregroundStyle(.orange)
                        }
                    }

                    Text(appState.t("外置开源引擎统一安装至 ~/Library/Application Support/HakuPlay/Runtimes/ 并以独立子进程隔离运行。", "External GPL/LGPL engines install into ~/Library/Application Support/HakuPlay/Runtimes/ and run as isolated child processes."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)

                    HStack(spacing: 8) {
                        Text("\(PlayfolioBrand.name) \(appState.appUpdateManager.currentVersionBadge)")
                            .font(.caption2.monospaced())
                            .foregroundStyle(.tertiary)

                        switch appState.appUpdateManager.state {
                        case .idle:
                            Button(appState.t("检查主程序更新", "Check App Release")) {
                                appState.checkForAppUpdate(userInitiated: true)
                            }
                            .buttonStyle(.link)
                            .font(.caption2)
                        case .checking:
                            Text(appState.t("正在检测 GitHub Releases...", "Checking GitHub releases..."))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        case .upToDate(let current):
                            Text("\(appState.t("已是最新版本", "Up to date")) (v\(current))")
                                .font(.caption2)
                                .foregroundStyle(.green)
                        case .available(let release):
                            Button("\(appState.t("更新至", "Update to")) v\(release.version.formatted)") {
                                appState.selectedSettingsTab = .general
                                appState.selectedSidebar = .settings
                            }
                            .buttonStyle(.link)
                            .font(.caption2.weight(.semibold))
                        case .downloading(let release, let progress):
                            Text("\(appState.t("正在下载更新", "Downloading")) v\(release.version.formatted) (\(Int((progress * 100).rounded()))%)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        case .preparingSignature:
                            Text(appState.t("正在签名更新包...", "Signing update..."))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        case .readyToRestart(let release, _):
                            Button(appState.t("重启升级 v\(release.version.formatted)", "Restart to v\(release.version.formatted)")) {
                                appState.installAndRelaunchAppUpdate()
                            }
                            .buttonStyle(.link)
                            .font(.caption2.weight(.semibold))
                        case .failed:
                            Button(appState.t("重试检查更新", "Retry App Update Check")) {
                                appState.checkForAppUpdate(userInitiated: true)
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
                            Text(appState.t("检测中...", "Checking..."))
                        }
                    } else {
                        Label(appState.t("检查更新", "Check Updates"), systemImage: "arrow.triangle.2.circlepath")
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(appState.updateChecker.isChecking)

                Button(appState.t("打开目录", "Open Folder")) {
                    appState.openRuntimesFolder()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button(appState.t("安装日志", "Install Log")) {
                    appState.openInstallLog()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button(appState.t("重新扫描", "Rescan")) {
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
                            title: appState.t("Tier 1 · 内置与原生解释器", "Tier 1 · Built-in & Native Interpreters"),
                            runtimes: tier1Runtimes,
                            onRequestUninstall: { dialogModel.pendingTarget = $0 }
                        )
                    }
                    if !tier2Runtimes.isEmpty {
                        RuntimeTierSection(
                            title: appState.t("Tier 2 · 模块化按需运行时", "Tier 2 · Modular On-Demand Runtimes"),
                            runtimes: tier2Runtimes,
                            onRequestUninstall: { dialogModel.pendingTarget = $0 }
                        )
                    }
                    if !tier3Runtimes.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            RuntimeTierSection(
                                title: appState.t("Tier 3 · Windows 兼容层 (Micro-Wine)", "Tier 3 · Windows Compatibility Layer (Micro-Wine)"),
                                runtimes: tier3Runtimes,
                                onRequestUninstall: { dialogModel.pendingTarget = $0 }
                            )
                            MicroWineContainerCard(onRequestPrefixReset: {
                                dialogModel.confirmingPrefixReset = true
                            })
                        }
                    }
                }
            }
            .macOSScrollGutter(leading: 20, trailing: 22, top: 20, bottom: 48, indicatorTrailing: 4, indicatorVertical: 6)
        }
        .confirmationDialog(
            appState.t("重置默认 Micro-Wine 容器？", "Reset Default Micro-Wine Prefix?"),
            isPresented: Binding(
                get: { dialogModel.confirmingPrefixReset },
                set: { if !$0 { dialogModel.confirmingPrefixReset = false } }
            ),
            titleVisibility: .visible
        ) {
            Button(appState.t("确认重置容器", "Reset Prefix"), role: .destructive) {
                Task {
                    await appState.resetDefaultWinePrefix()
                    dialogModel.confirmingPrefixReset = false
                }
            }
            Button(appState.t("取消", "Cancel"), role: .cancel) {
                dialogModel.confirmingPrefixReset = false
            }
        } message: {
            Text(appState.t("将清理共享容器目录 (~/Library/Application Support/HakuPlay/WinePrefixes/default) 并停止 wineserver，不会删除你的游戏原文件。", "Deletes the shared Wine container (~Library/Application Support/HakuPlay/WinePrefixes/default) and stops wineserver. Your imported game folders are untouched."))
        }
        .confirmationDialog(
            appState.t("卸载 \(dialogModel.pendingTarget?.descriptor.name ?? "运行时")？", "Uninstall \(dialogModel.pendingTarget?.descriptor.name ?? "Runtime")?"),
            isPresented: Binding(
                get: { dialogModel.pendingTarget != nil },
                set: { if !$0 { dialogModel.pendingTarget = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let target = dialogModel.pendingTarget {
                Button(appState.t("移至废纸篓 (\(RuntimeStorageManager.formatBytes(target.diskSizeBytes)))", "Move to Trash (\(RuntimeStorageManager.formatBytes(target.diskSizeBytes)))")) {
                    Task {
                        await appState.uninstallRuntime(target.descriptor.id, moveToTrash: true)
                        dialogModel.pendingTarget = nil
                    }
                }
                Button(appState.t("彻底删除", "Delete Permanently"), role: .destructive) {
                    Task {
                        await appState.uninstallRuntime(target.descriptor.id, moveToTrash: false)
                        dialogModel.pendingTarget = nil
                    }
                }
                Button(appState.t("取消", "Cancel"), role: .cancel) {
                    dialogModel.pendingTarget = nil
                }
            }
        } message: {
            if let target = dialogModel.pendingTarget {
                Text(appState.t("将清理受管目录 ~/Library/Application Support/HakuPlay/Runtimes/\(target.descriptor.id.rawValue)/ 并释放 \(RuntimeStorageManager.formatBytes(target.diskSizeBytes))，不会影响任何游戏与存档。", "This removes the managed copy at ~/Library/Application Support/HakuPlay/Runtimes/\(target.descriptor.id.rawValue)/ and reclaims \(RuntimeStorageManager.formatBytes(target.diskSizeBytes)). Game files and saves are untouched."))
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

                    Text(desc.localizedDescription(appState.lang))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(resolved.isAvailable ? Color.green : Color.orange)
                            .frame(width: 7, height: 7)
                        Text(resolved.localizedSourceDescription(appState.lang))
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
                    Text(appState.t("正在检索最新 macOS 构建...", "Resolving latest macOS build..."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            case .downloading(let progress, let detail):
                VStack(alignment: .leading, spacing: 4) {
                    ProgressView(value: progress)
                        .progressViewStyle(.linear)
                    Text(appState.t("正在下载 \(detail)...", "Downloading \(detail)..."))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            case .extracting:
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text(appState.t("正在解压并清理 macOS 安全隔离标记...", "Extracting runtime & clearing macOS quarantine..."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            case .failed(let message):
                HStack(spacing: 8) {
                    Text(appState.t("安装失败：\(message)", "Install error: \(message)"))
                        .font(.caption)
                        .foregroundStyle(.red)
                    Button(appState.t("查看日志", "View Log")) {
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
                    if installState.isInProgress {
                        Button(appState.t("取消", "Cancel")) {
                            appState.cancelRuntimeInstall(desc.id)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .tint(.red)
                    } else if case .updateAvailable(_, let latest) = updateStatus, canAutoInstall {
                        Button {
                            appState.installRuntime(desc.id)
                        } label: {
                            Label("\(appState.t("升级至", "Update to")) \(latest)", systemImage: "arrow.up.circle.fill")
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.orange)
                        .controlSize(.small)
                    } else if !resolved.isAvailable && canAutoInstall {
                        Button {
                            appState.installRuntime(desc.id)
                        } label: {
                            Label(appState.t("一键安装", "One-Click Install"), systemImage: "arrow.down.circle.fill")
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    } else if resolved.isAvailable {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                            Text(appState.t("已安装", "Installed"))
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.green)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Color.green.opacity(0.14), in: Capsule())
                    }

                    if !resolved.isAvailable {
                        Button(appState.t("手动定位 .app / 程序...", "Locate .app / Binary...")) {
                            appState.locateRuntimeBinary(for: desc.id)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }

                    if resolved.isAvailable {
                        Button {
                            appState.revealRuntimeInFinder(resolved)
                        } label: {
                            Image(systemName: "folder")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .help(appState.t("在 Finder 显示", "Reveal in Finder"))

                        if resolved.isManagedByHakuPlay {
                            Button(role: .destructive) {
                                onRequestUninstall()
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .tint(.red)
                            .help(appState.t("卸载并释放磁盘空间", "Uninstall & reclaim disk space"))
                        }

                        Menu {
                            if canAutoInstall {
                                Button {
                                    appState.installRuntime(desc.id)
                                } label: {
                                    Label(appState.t("重装最新版", "Reinstall Latest"), systemImage: "arrow.clockwise")
                                }
                            }
                            Button {
                                appState.locateRuntimeBinary(for: desc.id)
                            } label: {
                                Label(appState.t("手动定位 .app / 程序...", "Locate .app / Binary..."), systemImage: "magnifyingglass")
                            }
                            if resolved.sourceDescription == "Custom Path" {
                                Button(appState.t("清除自定义路径", "Clear Custom Path")) {
                                    appState.clearRuntimeBinary(for: desc.id)
                                }
                            }
                            if let releaseURL = URL(string: desc.releasesURL), !desc.releasesURL.isEmpty {
                                Divider()
                                Link(destination: releaseURL) {
                                    Label(appState.t("官方发布页 ↗", "Official Releases ↗"), systemImage: "safari")
                                }
                            }
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 4)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .help(appState.t("重装、手动定位或打开发布页", "Reinstall, locate binary, or open releases"))
                    }

                    Spacer()

                    if !resolved.isAvailable, let releaseURL = URL(string: desc.releasesURL), !desc.releasesURL.isEmpty {
                        Link(appState.t("官方发布页 ↗", "Official Releases ↗"), destination: releaseURL)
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
                Text(appState.t("检测中...", "Checking..."))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        case .upToDate(let latest):
            Text(appState.t("最新: \(latest)", "Latest: \(latest)"))
                .font(.caption2)
                .foregroundStyle(.green)
        case .updateAvailable(_, let latest):
            Text(appState.t("有新版: \(latest)", "Update available: \(latest)"))
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.orange)
        case .notInstalled(let latest):
            Text(appState.t("可下载: \(latest)", "Available: \(latest)"))
                .font(.caption2)
                .foregroundStyle(.secondary)
        case .failed(let msg):
            VStack(alignment: .trailing, spacing: 2) {
                Button {
                    Task { await appState.checkSingleRuntimeUpdate(for: resolved.descriptor.id) }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 9, weight: .bold))
                        Text(appState.t("检查失败 · 重试", "Check failed · Retry"))
                            .font(.caption2.weight(.medium))
                    }
                    .foregroundStyle(.red)
                }
                .buttonStyle(.plain)

                Text(RuntimeUpdateChecker.localizedFailureSummary(for: msg, lang: appState.lang))
                    .font(.system(size: 10))
                    .foregroundStyle(.red.opacity(0.82))
                    .lineLimit(1)
            }
            .help("\(msg)\n\(appState.t("点击单独重试检测该运行时。", "Click to retry checking this runtime."))")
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
                Text(appState.t("Micro-Wine 容器与 DXMT 工具", "Micro-Wine Container & DXMT Tools"))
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
                    Text(appState.t(
                        "推荐为现代 Unity 与 Direct3D 11 视觉小说安装，将 D3D10/11 实时转译为 Apple Metal。",
                        "Recommended companion for modern Unity & Direct3D 11 visual novels on Apple Silicon."
                    ))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }

                Spacer()

                if dxmtState.isInProgress {
                    Button(appState.t("取消", "Cancel")) {
                        appState.cancelDXMTInstall()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .tint(.red)
                } else if !wineStatus.dxmtInstalled {
                    Button {
                        appState.installDXMT()
                    } label: {
                        Label(appState.t("安装 DXMT", "Install DXMT"), systemImage: "arrow.down.circle.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                } else {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                        Text(appState.t("已安装", "Installed"))
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.green)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Color.green.opacity(0.14), in: Capsule())

                    Button(role: .destructive) {
                        Task { await appState.uninstallDXMT(moveToTrash: true) }
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .tint(.red)
                    .help(appState.t("移除托管的 DXMT 组件", "Remove managed DXMT package"))

                    Menu {
                        Button {
                            appState.installDXMT()
                        } label: {
                            Label(appState.t("重装 DXMT", "Reinstall DXMT"), systemImage: "arrow.clockwise")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 4)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help(appState.t("重装或维护 DXMT", "Reinstall or maintain DXMT"))
                }
            }

            switch dxmtState {
            case .fetchingMetadata:
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini)
                    Text(appState.t("正在获取最新 DXMT 版本...", "Resolving latest DXMT release..."))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            case .downloading(let progress, let detail):
                VStack(alignment: .leading, spacing: 3) {
                    ProgressView(value: progress).progressViewStyle(.linear)
                    Text(appState.t("正在下载 DXMT: \(detail)", "Downloading DXMT: \(detail)"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            case .extracting:
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini)
                    Text(appState.t("正在解压 DXMT...", "Extracting DXMT..."))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            case .failed(let msg):
                Text(appState.t("DXMT 错误：\(msg)", "DXMT error: \(msg)"))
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
                            Text(appState.t("默认容器前缀 (Prefix)", "Default Container Prefix"))
                                .font(.caption.weight(.semibold))
                            let prefixBadgeText: String = {
                                if !wineStatus.defaultPrefixReady { return appState.t("未初始化", "Not Initialized") }
                                return wineStatus.defaultPrefixNeedsUpgrade
                                    ? appState.t("CJK 字体可升级", "CJK Font Update Ready")
                                    : appState.t("已就绪 (CJK 字体完成)", "Initialized (CJK Fonts Ready)")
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
                        Text(appState.t(
                            "\(wineStatus.prefixCount) 个容器目录 · 占用 \(RuntimeStorageManager.formatBytes(wineStatus.totalPrefixBytes))",
                            "\(wineStatus.prefixCount) prefix(es) · \(RuntimeStorageManager.formatBytes(wineStatus.totalPrefixBytes)) on disk"
                        ))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                HStack(spacing: 8) {
                    Button {
                        Task { await appState.initializeDefaultWinePrefix() }
                    } label: {
                        Label(
                            wineStatus.defaultPrefixReady ? appState.t("校验容器环境", "Re-verify Prefix") : appState.t("初始化容器", "Init Prefix"),
                            systemImage: "wrench.and.screwdriver"
                        )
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

                    Button(appState.t("打开 C: 盘", "Open C: Drive")) {
                        appState.openWinePrefixDriveC()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button(appState.t("结束 Wineserver", "Kill Wineserver")) {
                        appState.killWineServer()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(!wineInstalled)

                    Spacer()

                    if wineStatus.defaultPrefixReady {
                        Button(appState.t("重置容器", "Reset Prefix"), role: .destructive) {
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
