import SwiftUI
import HakuCore

private final class ControlPopoverState: ObservableObject {
    @Published var showing = false
    @Published var savedFeedback = false
}

struct SessionDisplayButton: View {
    let appState: AppState
    let session: RunningSession
    var compact = false
    @StateObject private var panel = ControlPopoverState()

    var body: some View {
        let active = session.isUpscalingActive
        Button {
            panel.showing.toggle()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: active ? "sparkles" : "display")
                Text(session.displayBadge(appState.lang, telemetry: appState.telemetryMonitor.telemetryBySession[session.id]))
                if !compact { Image(systemName: "chevron.down").font(.system(size: 8)) }
            }
            .font(.system(size: 11, weight: .semibold))
            .padding(.horizontal, 7).frame(height: 23)
            .background(active ? Color.accentColor.opacity(0.19) : Color.primary.opacity(0.08),
                        in: RoundedRectangle(cornerRadius: 7))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).fixedSize()
        .accessibilityLabel(appState.t("画面增强", "Enhancement"))
        .accessibilityValue(session.enhancement.title(appState.lang))
        .help(appState.t("查看实际处理尺寸，调整本次游戏画面", "Check resolution and adjust this session"))
        .popover(isPresented: $panel.showing) {
            EnhancementPanel(session: session, lang: appState.lang,
                             telemetry: appState.telemetryMonitor.telemetryBySession[session.id],
                             select: { mode in
                appState.updateSessionControl(session, upscaleFactor: mode.factor, upscaleStyle: mode.style)
            }, changeLimit: { limit in
                appState.updateSessionControl(session, limit: limit)
            }, saveAsDefault: (session.allowsEnhancement && !session.legacyEnhancement) ? {
                Task { await appState.saveSessionEnhancementAsGameDefault(session) }
            } : nil)
        }
        .onChange(of: session.isRunning) { _, running in if !running { panel.showing = false } }
    }
}

struct EnhancementChoices: View {
    let lang: AppLanguage
    let selection: EnhancementMode?
    let select: (EnhancementMode) -> Void
    var unavailable: String? = nil

    var body: some View {
        VStack(spacing: 5) {
            ForEach(EnhancementMode.allCases) { mode in
                let chosen = selection == mode
                Button { select(mode) } label: {
                    HStack(spacing: 12) {
                        Image(systemName: mode.symbol).font(.title3).frame(width: 22)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(mode.title(lang)).font(.system(size: 13, weight: .semibold))
                            Text(mode.detail(lang)).font(.caption).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: chosen ? "checkmark.circle.fill" : "circle")
                            .font(.title3).foregroundStyle(chosen ? Color.accentColor : .secondary)
                    }
                    .padding(10).contentShape(Rectangle())
                    .background(chosen ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.035),
                                in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(chosen ? Color.accentColor.opacity(0.6) : .clear))
                }
                .buttonStyle(.plain)
                .disabled(mode != .original && unavailable != nil)
                .accessibilityAddTraits(chosen ? .isSelected : [])
                .accessibilityValue(chosen ? L10n.t("已选中", "Selected", lang) : "")
            }
        }
    }
}

struct EnhancementLimitPicker: View {
    let lang: AppLanguage
    @Binding var limit: EnhancementLimit
    var body: some View {
        HStack {
            Text(L10n.t("处理上限", "Processing limit", lang)).font(.subheadline)
            Spacer()
            Picker(L10n.t("处理上限", "Processing limit", lang), selection: $limit) {
                ForEach(EnhancementLimit.allCases, id: \.self) { value in
                    Text(value.title(lang)).tag(value)
                }
            }.labelsHidden().fixedSize()
        }
        .help(L10n.t("仅限制处理开销，窗口仍可自由缩放。", "Limit processing without limiting window size.", lang))
    }
}

struct EnhancementPanel: View {
    let session: RunningSession
    let lang: AppLanguage
    let telemetry: GameSessionTelemetry?
    let select: (EnhancementMode) -> Void
    let changeLimit: (EnhancementLimit) -> Void
    var saveAsDefault: (() -> Void)? = nil
    @StateObject private var saveState = ControlPopoverState()

    private func t(_ zh: String, _ en: String) -> String { L10n.t(zh, en, lang) }
    private var info: PresentationInfo? {
        if session.backend == .wkWebView { return session.webPresentation }
        guard let tel = telemetry, tel.sessionID == session.id, tel.sampledAt >= session.upscaleChangedAt,
              let p = tel.presentation, p.mode == session.enhancement.rawValue,
              p.limit == session.enhancementLimit.rawValue else { return nil }
        return p
    }
    private var unavailable: String? {
        if let factor = session.dxmtSwapchainUpscalingFactor, factor > 1.0 {
            let factorStr = factor.truncatingRemainder(dividingBy: 1) == 0 ? String(format: "%.0f", factor) : String(format: "%.1f", factor)
            return t(
                "DXMT MetalFX 交换链 (\(factorStr)×) 已接管底层 D3D11 超分，已自动暂停外层窗口增强以避免双重缩放",
                "DXMT MetalFX swapchain (\(factorStr)×) handles D3D11 upscaling natively; outer enhancement is paused to prevent double scaling"
            )
        }
        if session.game.usesNativeWineWindow { return t("Wine 原生窗口已接管显示", "Wine controls this window") }
        if !session.allowsEnhancement { return t("此运行组件暂不支持画面增强", "This runtime cannot enhance frames") }
        if info?.state == .finalOnly { return t("仅取得最终画面，无法访问原图", "Only the final frame is available") }
        return nil
    }
    private var status: String {
        if let unavailable { return unavailable }
        guard session.isUpscalingActive else { return t("原画 · 等比显示", "Original · Fit to window") }
        switch info?.state {
        case .active:
            if session.backend == .wkWebView { return t("网页画布 · WebGL 2", "Web canvas · WebGL 2") }
            switch telemetry?.nativeUpscaleBackend {
            case .metalPixel: return t("像素画 · 直接采样", "Pixel art · Direct sampling")
            case .metalFX: return info?.stages == 2 ? t("MetalFX · 双级", "MetalFX · Two passes") : t("MetalFX · 空间增强", "MetalFX · Spatial")
            case .metalFSR1: return t("FSR 1 兼容 · 边缘增强", "FSR 1 compatible · Spatial")
            default: break
            }
        case .noGrowth: return t("待机 · 无需放大或已达处理上限", "Idle · No enlargement within limit")
        case .unavailable: return t("增强不可用 · 使用原画", "Unavailable · Showing original")
        default: break
        }
        return t("待机 · 等待渲染器确认", "Idle · Waiting for renderer")
    }
    private func row(_ title: String, _ width: Int, _ height: Int, fallback: String = "—") -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Spacer()
            Text(width > 0 && height > 0 ? "\(width) × \(height)" : fallback).monospacedDigit()
        }.font(.callout)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(t("画面增强", "Enhancement")).font(.headline)
                Spacer()
                Text(session.game.displayTitle).lineLimit(1).truncationMode(.middle)
                    .font(.caption).foregroundStyle(.secondary)
            }
            if session.legacyEnhancement {
                Text(t("✓ 沿用旧版处理。选择下方模式可在本次游戏中切换。", "✓ Legacy processing. Select a mode to switch for this session."))
                    .font(.caption)
            }
            EnhancementChoices(lang: lang, selection: session.legacyEnhancement ? nil : session.enhancement,
                               select: select, unavailable: unavailable)
            if session.enhancement == .automatic && !session.legacyEnhancement && unavailable == nil {
                EnhancementLimitPicker(lang: lang, limit: Binding(get: { session.enhancementLimit }, set: { changeLimit($0) }))
            }
            VStack(alignment: .leading, spacing: 7) {
                Label(status, systemImage: info?.state == .active ? "checkmark.circle.fill" : "info.circle")
                    .font(.subheadline.bold()).fixedSize(horizontal: false, vertical: true)
                if let p = info {
                    Divider()
                    row(t("游戏原图", "Source"), p.sourceWidth, p.sourceHeight)
                    row(t("增强处理", "Processing"), p.state == .active ? p.workWidth : 0, p.workHeight,
                        fallback: t("跳过", "Skipped"))
                    row(t("显示区域", "Display"), p.displayWidth, p.displayHeight)
                    if p.state == .active && p.workWidth + 1 < p.displayWidth {
                        Text(t("其余部分由等比例缩放完成。", "The rest uses proportional scaling."))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 11))
            HStack {
                Text(t("仅本次游戏生效 · 窗口可自由等比缩放", "This session only · Resize freely"))
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                if let saveAsDefault {
                    Button {
                        saveAsDefault()
                        saveState.savedFeedback = true
                        Task { @MainActor in
                            try? await Task.sleep(for: .seconds(1.8))
                            saveState.savedFeedback = false
                        }
                    } label: {
                        Label(
                            saveState.savedFeedback ? t("已保存", "Saved") : t("设为本游戏默认", "Save as Default"),
                            systemImage: saveState.savedFeedback ? "checkmark.circle.fill" : "square.and.arrow.down"
                        )
                        .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .tint(saveState.savedFeedback ? .green : .accentColor)
                }
            }
        }.padding(16).frame(width: 350)
    }
}

struct SessionAudioControl: View {
    let appState: AppState
    let session: RunningSession
    var compact = false
    @StateObject private var panel = ControlPopoverState()

    var body: some View {
        HStack(spacing: 2) {
            Button { appState.updateSessionControl(session, muted: !session.isMuted) } label: {
                Image(systemName: session.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .foregroundStyle(session.isMuted ? Color.red : .primary)
                    .frame(width: 22, height: 23).contentShape(Rectangle())
            }
            .help(session.isMuted ? appState.t("恢复声音", "Unmute") : appState.t("静音", "Mute"))
            Button { panel.showing.toggle() } label: {
                HStack(spacing: 3) {
                    Text("\(Int((session.volume * 100).rounded()))%").monospacedDigit()
                    if !compact { Image(systemName: "chevron.down").font(.system(size: 8)) }
                }.padding(.trailing, 6).frame(height: 23).contentShape(Rectangle())
            }
            .accessibilityLabel(appState.t("游戏音量", "Game volume"))
            .popover(isPresented: $panel.showing) {
                GameVolumePanel(session: session, lang: appState.lang) { value, mute in
                    appState.updateSessionControl(session, volume: value, muted: mute)
                }
            }
        }
        .buttonStyle(.plain).font(.system(size: 11, weight: .semibold)).fixedSize()
        .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 7))
        .disabled(!session.supportsLiveAudio)
        .help(session.supportsLiveAudio ? appState.t("点击百分比调节音量", "Click the percentage for volume") :
                appState.t("请使用游戏内音量控制", "Use in-game volume controls"))
        .onChange(of: session.isRunning) { _, running in if !running { panel.showing = false } }
    }
}

struct GameVolumePanel: View {
    let session: RunningSession
    let lang: AppLanguage
    let update: (Double?, Bool?) -> Void

    var body: some View {
        let title = L10n.t("游戏音量", "Game volume", lang)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                Text("\(Int((session.volume * 100).rounded()))%").monospacedDigit().bold()
            }
            Text(session.game.displayTitle).lineLimit(1).font(.caption).foregroundStyle(.secondary)
            Slider(value: Binding(get: { session.volume }, set: { update(($0 * 100).rounded() / 100, nil) }), in: 0...1)
                .accessibilityValue("\(Int((session.volume * 100).rounded()))%")
                .accessibilityLabel(title)
            Toggle(L10n.t("静音", "Mute", lang), isOn: Binding(get: { session.isMuted }, set: { update(nil, $0) }))
                .toggleStyle(.switch).controlSize(.small)
        }.frame(width: 222).padding(16)
    }
}

struct GameSpeedPicker: View {
    let appState: AppState
    let session: RunningSession
    var body: some View {
        let speeds = Array(Set([0.5, 1.0, 1.2, 1.5, 2.0, 3.0, session.speedMultiplier])).sorted()
        Menu {
            ForEach(speeds, id: \.self) { speed in
                let selected = abs(session.speedMultiplier - speed) < 0.01
                Button {
                    appState.updateSessionControl(session, speed: speed)
                } label: {
                    if selected {
                        Label("\(speed.formatted(.number.precision(.fractionLength(0...2))))×", systemImage: "checkmark")
                    } else {
                        Text("\(speed.formatted(.number.precision(.fractionLength(0...2))))×")
                    }
                }
            }
        } label: {
            HStack(spacing: 3) {
                Text("\(session.speedMultiplier.formatted(.number.precision(.fractionLength(0...2))))×")
                    .monospacedDigit()
                Image(systemName: "chevron.down")
                    .font(.system(size: 8))
            }
            .font(.system(size: 11, weight: .semibold))
            .padding(.horizontal, 7)
            .frame(height: 23)
            .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 7))
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .accessibilityLabel(appState.t("游戏速度", "Game speed"))
        .accessibilityValue("\(session.speedMultiplier.formatted(.number.precision(.fractionLength(0...2))))×")
    }
}
