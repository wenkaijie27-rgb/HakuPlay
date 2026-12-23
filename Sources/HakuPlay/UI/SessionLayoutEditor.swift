import HakuCore
import SwiftUI

@MainActor private final class LayoutDraft: ObservableObject {
    @Published var popup = false
    @Published var undoBar: [SessionLayout] = []
    @Published var undoPopup: [SessionLayout] = []
    let demos: [RunningSession] = ["竞技场之神", "Moonlight · Chapter II"].enumerated().map { n, title in
        let s = RunningSession(game: GameEntry(title: title, rootPath: "/tmp", engine: .windowsNative), backend: .microWine)
        s.supportsLiveAudio = true
        s.supportsLiveSpeed = true
        s.volume = n == 0 ? 0.75 : 0.35
        s.upscaleFactor = n == 0 ? .adaptive : .off1x
        return s
    }
}

struct SessionLayoutEditor: View {
    let appState: AppState
    @StateObject private var draft = LayoutDraft()
    private var popup: Bool { draft.popup }
    private var layout: SessionLayout {
        popup ? (appState.settings.sessionPopupLayout ?? .popup) : appState.settings.resolvedSessionBar
    }
    private func t(_ zh: String,_ en: String) -> String { appState.t(zh,en) }
    private func apply(_ next: SessionLayout, remember: Bool = true) {
        guard next != layout else { return }
        if popup {
            if remember { draft.undoPopup.append(layout) }
            appState.settings.sessionPopupLayout = next
        } else {
            if remember { draft.undoBar.append(layout) }
            appState.settings.sessionBarLayout = next
        }
    }
    private func name(_ id: String) -> String {
        let labels = ["status":t("状态","Status"), "title":t("游戏名称","Game"), "engine":t("引擎","Engine"),
                      "duration":t("运行时长","Time"), "gap":t("弹性间距","Spacer"), "logs":t("日志","Logs"),
                      "memory":t("内存","RAM"), "audio":t("音量","Volume"), "speed":t("倍速","Speed"),
                      "display":t("画面增强","Display"), "stop":t("停止","Stop")]
        return labels[id] ?? id.uppercased()
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                ForEach([(false, t("主窗口底栏", "Window bar")), (true, t("弹窗 · 运行中游戏", "Popup · Active games"))], id: \.0) { option in
                    let isSelected = draft.popup == option.0
                    Button {
                        draft.popup = option.0
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .font(.caption)
                                .foregroundStyle(isSelected ? Color.black : Color.secondary)
                            Text(option.1)
                                .font(.caption.weight(isSelected ? .semibold : .medium))
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .foregroundStyle(isSelected ? .black : .primary)
                        .background(
                            isSelected ? Color.accentColor : Color.primary.opacity(0.06),
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(isSelected ? Color.clear : Color.primary.opacity(0.10), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                    .accessibilityValue(isSelected ? t("已选中", "Selected") : "")
                }
                Spacer(minLength: 0)
            }
            HStack {
                Menu(t("预设","Presets")) {
                    Button(t("精简","Minimal")) { apply(.minimal) }
                    Button(t("性能监控","Monitor")) { apply(.monitor) }
                    Button(t("常用控制","Controls")) { apply(SessionLayout(["title","gap","audio","speed","display"], compact:true)) }
                }.fixedSize()
                Toggle(t("紧凑","Compact"), isOn: Binding(get:{ layout.compact }, set:{ apply(SessionLayout(layout.items,compact:$0)) }))
                    .toggleStyle(.switch)
                Spacer()
                Button(t("撤销","Undo")) {
                    if let last = popup ? draft.undoPopup.popLast() : draft.undoBar.popLast() { apply(last, remember:false) }
                }.disabled(popup ? draft.undoPopup.isEmpty : draft.undoBar.isEmpty)
                Button(t("恢复默认","Reset")) { apply(popup ? .popup : .bar) }
            }.controlSize(.small)
            Text(t("双游戏预览 · 点编号切换控制目标，点名称进入游戏","Two-game preview · Number selects a target, title opens game"))
                .font(.caption).foregroundStyle(.secondary)
            VStack(spacing: 4) {
                ForEach(Array(draft.demos.enumerated()),id:\.element.id) { n, demo in
                    SessionStrip(appState:appState,session:demo,layout:layout,number:n+1,selected:n==0,preview:true)
                }
            }.allowsHitTesting(false).accessibilityHidden(true)
                .padding(6).frame(minWidth: 0, maxWidth: popup ? 420 : .infinity)
                .clipped()
                .background(.quaternary.opacity(0.6),in:RoundedRectangle(cornerRadius:12))
            Text(t("显示顺序 · 弹性间距分隔左右两组。空间不足时从「…」访问全部控制。","Order · Spacer separates groups. All controls remain under …"))
                .font(.caption).foregroundStyle(.secondary)
            ForEach(layout.items,id:\.self) { id in
                let index = layout.items.firstIndex(of:id) ?? 0
                HStack {
                    Image(systemName:id == "gap" ? "arrow.left.and.right" : "checkmark.circle.fill").foregroundStyle(Color.accentColor)
                    Text(name(id)).font(.callout)
                    Spacer()
                    ForEach([-1,1],id:\.self) { offset in
                        Button {
                            var next = layout
                            guard next.items.indices.contains(index+offset) else { return }
                            next.items.swapAt(index,index+offset)
                            apply(next)
                        } label: { Image(systemName: offset < 0 ? "chevron.up" : "chevron.down").frame(width:20) }
                        .disabled(!layout.items.indices.contains(index+offset))
                        .help(offset < 0 ? t("上移","Up") : t("下移","Down"))
                    }
                    Button { var next = layout; next.items.removeAll { $0 == id }; apply(next) }
                    label: { Image(systemName:"eye.slash").frame(width:20) }.help(t("隐藏","Hide"))
                }.controlSize(.small)
            }
            let hidden = SessionLayout.fields.filter { !layout.items.contains($0) }
            if !hidden.isEmpty {
                Divider()
                LazyVGrid(columns:[GridItem(.adaptive(minimum:95))],alignment:.leading) {
                    ForEach(hidden,id:\.self) { id in
                        Button { var next = layout; next.items.append(id); apply(next) }
                        label: { Label(name(id), systemImage:"plus") }.controlSize(.small)
                    }
                }
            }
        }
    }
}

