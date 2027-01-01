import AppKit
import SwiftUI

struct WatchStar: View {
    let favorite: Favorite
    @ObservedObject var m: Meter
    var saved: Bool { m.watch.saved.contains(favorite) }
    var body: some View {
        Button {
            m.star(favorite)
        } label: {
            Image(systemName: saved ? "star.fill" : "star").font(face(14, .medium))
                .foregroundColor(saved ? Color(0xe59912) : Color(0x8996a9)).frame(width: 24, height: 30)
                .contentShape(Rectangle())
        }.buttonStyle(.plain).help(
            (saved ? lang("取消关注 ", "Unpin ") : lang("关注并置顶 ", "Pin ")) + tr(favorite.display)
        )
        .accessibilityLabel((saved ? lang("取消关注 ", "Unpin ") : lang("关注 ", "Pin ")) + tr(favorite.display))
    }
}
struct SingleCheck: View {
    @ObservedObject var m: Meter
    let target: Target
    var jump = false
    var busy: Bool { m.checkingIDs.contains(target.id) }
    var enabled: Bool { !m.testing && m.snapshot.connected && !m.snapshot.needsFixed }
    var body: some View {
        Button {
            m.startTest(single: target, jump: jump)
        } label: {
            Text(
                busy
                    ? lang("检测中", "Busy…")
                    : m.activeReport?.results[target.id] == nil ? lang("检测", "Check") : lang("复测", "Retest")
            )
            .font(face(12, .semibold)).lineLimit(1).minimumScaleFactor(0.74).frame(width: 51, height: 27)
            .foregroundColor(enabled || busy ? .ocean : .soft)
            .background(Color.ocean.opacity(0.09), in: RoundedRectangle(cornerRadius: 7))
        }.buttonStyle(.plain).disabled(!enabled)
            .help(lang("只检测 ", "Check only ") + tr(target.title) + " · " + target.host)
            .accessibilityLabel(lang("单独检测 ", "Check ") + tr(target.title))
    }
}
struct Inactive: View {
    let f: Favorite
    @ObservedObject var m: Meter
    var body: some View {
        HStack(spacing: 7) {
            WatchStar(favorite: f, m: m)
            Identity(name: f.display, size: 25)
            Text(tr(f.display)).font(face(14, .semibold)).lineLimit(1).truncationMode(.middle)
            Spacer(minLength: 0)
            Text(lang("暂无活动", "No activity")).font(face(12)).foregroundColor(.soft)
            if let t = Target.supported.first(where: { $0.favorite == f }) {
                SingleCheck(m: m, target: t, jump: true)
            }
        }.padding(.horizontal, 10).frame(height: 43).background(Color(0xfffbf1))
    }
}
struct SettingsView: View {
    @ObservedObject var m: Meter
    let d: LayoutSize
    @AppStorage("onlyFixedProfile") private var protectedCheck = false
    @AppStorage("skipGeo") private var skipGeo = false
    @AppStorage("probeSeconds") private var delay = 60
    @AppStorage("historyMinutes") private var minutes = 3
    @State private var v = ""
    @State private var q = ""
    @State private var askDelete = false
    @State private var savedNote = false
    func heading(_ s: String) -> some View {
        Text(s).font(face(16, .bold)).frame(maxWidth: .infinity, alignment: .leading)
    }
    func tip(_ s: String) -> some View {
        Text(s).font(face(12)).foregroundColor(.soft).fixedSize(horizontal: false, vertical: true)
    }
    func service(_ f: Favorite, _ selected: Bool) -> some View {
        HStack(spacing: 8) {
            WatchStar(favorite: f, m: m)
            Identity(name: f.display, size: 25)
            VStack(alignment: .leading, spacing: 2) {
                Text(tr(f.display)).font(face(14, .semibold)).lineLimit(1)
                if f.display != f.host { Text(f.host).font(face(11)).foregroundColor(.soft).lineLimit(1) }
            }
            Spacer(minLength: 2)
            if selected {
                if let t = Target.supported.first(where: { $0.favorite == f }) {
                    SingleCheck(m: m, target: t, jump: true)
                }
                Button {
                    m.move(f, -1)
                } label: {
                    Image(systemName: "arrow.up").frame(width: 21, height: 22)
                }
                .disabled(m.watch.saved.first == f).help(lang("上移", "Move up"))
                Button {
                    m.move(f, 1)
                } label: {
                    Image(systemName: "arrow.down").frame(width: 21, height: 22)
                }
                .disabled(m.watch.saved.last == f).help(lang("下移", "Move down"))
            } else {
                Button(lang("关注", "Pin")) { m.star(f) }.buttonStyle(.bordered)
            }
        }.padding(.horizontal, 9).frame(height: 49).background(
            selected ? Color(0xfffbef) : Color(0xf6f8fc), in: RoundedRectangle(cornerRadius: 10))
    }
    var watches: some View {
        VStack(alignment: .leading, spacing: 10) {
            heading(lang("关注网站 · ", "Pinned sites · ") + String(m.watch.saved.count))
            tip(
                lang(
                    "点星标置顶，按箭头调整顺序。名单只保存在这台 Mac。已关注的网站不会自动发起检测。",
                    "Click a star to pin a service. Use the arrows to reorder it. Pins stay on this Mac. Checks run only when requested."
                ))
            TextField(lang("搜索服务或输入域名", "Find a service or enter a domain"), text: $q).textFieldStyle(
                .roundedBorder
            ).controlSize(.large)
            ForEach(m.watch.saved.filter { $0.matches(q) }) { f in service(f, true) }
            heading(lang("添加关注", "Add a pin")).padding(.top, 5)
            let typed = Favorite.fromHost(q)
            if let typed = typed, typed.id.hasPrefix("s:"), !m.watch.saved.contains(typed), !typed.matches(q)
            {
                service(typed, false)
            }
            if let typed = typed, typed.id.hasPrefix("d:"), !m.watch.saved.contains(typed) {
                service(typed, false)
                tip(
                    lang(
                        "自定义域名只在实时访问中置顶，线路自检限内置服务。",
                        "Custom domains appear in Live. Route Check supports built-in services only."))
            }
            let options = Favorite.catalog.filter { !m.watch.saved.contains($0) && $0.matches(q) }
            if options.isEmpty && typed == nil {
                tip(lang("没有匹配的服务。也可从实时访问列表点星标添加。", "No matches. You can also pin sites from Live."))
            }
            LazyVStack(spacing: 6) { ForEach(options) { f in service(f, false) } }
        }
    }
    var refreshPage: some View {
        VStack(alignment: .leading, spacing: 14) {
            heading(lang("公网出口检测", "Public IP checks"))
            Picker(lang("复查间隔", "Check every"), selection: $delay) {
                Text(lang("30 秒", "30 sec")).tag(30)
                Text(lang("1 分钟", "1 min")).tag(60)
                Text(lang("3 分钟", "3 min")).tag(180)
                Text(lang("不定时复查", "No timer")).tag(0)
            }
            tip(
                lang(
                    "接入 Clash 后，启动和切换线路时都重新核对。此间隔不影响实时流量，也不会自动运行网站自检。",
                    "With Clash connected, public IPs are checked at launch and after route changes. This timer only affects public IP checks."
                ))
            Divider()
            heading(lang("访问列表", "Recent activity"))
            Picker(lang("记录保留", "Keep for"), selection: $minutes) {
                ForEach([1, 3, 5, 10], id: \.self) { n in Text(lang("\(n) 分钟", "\(n) min")).tag(n) }
            }
            tip(
                lang(
                    "记录只在内存中短暂保留，关闭应用清空。关注名单另行保存。",
                    "Recent connections stay in memory and clear when you quit. Pins are saved separately."))
            Divider()
            heading(lang("图表说明", "Reading the chart"))
            tip(
                lang(
                    "曲线为最近 60 秒内合计传输速度。国内、海外响应时间为各组检测站较快的一次 HTTPS 请求耗时，包含建连时间。",
                    "The chart shows aggregate throughput over 60 seconds. Times include connection setup and the fastest HTTPS response in each group."
                ))
        }
    }
    var exitPage: some View {
        VStack(alignment: .leading, spacing: 14) {
            heading(lang("核对海外公网地址", "Verify the global exit"))
            Badge(
                title: m.reference.isEmpty
                    ? lang("尚未设置", "No reference set")
                    : savedNote ? lang("已更新比对指纹", "Reference updated") : lang("本机已设置对照地址", "Reference saved"),
                color: m.reference.isEmpty ? .amber : .sea)
            SecureField(lang("输入你信任的完整公网 IP", "Enter the full public IP you expect"), text: $v)
                .textFieldStyle(.roundedBorder)
            HStack {
                Button(lang("保存对照地址", "Save IP")) {
                    m.setReference(v)
                    v = ""
                    savedNote = true
                }.disabled(!validIP(v)).buttonStyle(.borderedProminent)
                if !m.reference.isEmpty { Button(lang("取消对照", "Remove")) { askDelete = true } }
            }.confirmationDialog(
                lang("取消后将不再比对指定 IP", "Stop checking against this IP?"), isPresented: $askDelete,
                titleVisibility: .visible
            ) {
                Button(lang("取消对照", "Remove"), role: .destructive) {
                    m.setReference("")
                    savedNote = false
                }
                Button(lang("保留", "Keep"), role: .cancel) {}
            }
            tip(
                lang(
                    "两个海外检测站都匹配完整地址才会显示通过。本机仅保存对照地址指纹。",
                    "Both global checks must return the expected IP for a match. Only a digest is stored locally."
                ))
            Divider()
            Toggle(lang("仅在固定 209 规则生效时检测", "Require the fixed 209 profile"), isOn: $protectedCheck)
            tip(
                lang(
                    "只适用于专用配置。该选项只限制本工具的请求，不控制其他应用。",
                    "For a specific custom profile only. This pauses ViaGlance probes if the profile is missing. Other apps are unaffected."
                ))
        }
    }
    var privacy: some View {
        VStack(alignment: .leading, spacing: 14) {
            heading(lang("地址显示", "IP display"))
            Toggle(
                lang("隐藏 IP", "Hide IP"),
                isOn: Binding(get: { m.hidden }, set: { if $0 != m.hidden { m.toggleHide() } }))
            Picker(
                lang("眼睛按钮的遮挡方式", "Masking style"),
                selection: Binding(get: { m.partial }, set: { m.masking($0) })
            ) {
                Text(lang("全部隐藏", "Hide the full address")).tag(false)
                Text(lang("只遮中间两段", "Hide the two middle sections")).tag(true)
            }.pickerStyle(.radioGroup)
            Text(m.partial ? "203.•••.•••.28" : "•••.•••.•••.•••").font(digits(17)).foregroundColor(.ocean)
            tip(
                lang(
                    "遮挡时节点名称、位置和 Wi-Fi 名称也会隐藏。IPv6 地址始终全遮。应用名和域名仍可见。",
                    "Masking also hides relay names, locations and Wi-Fi names. IPv6 addresses are always fully masked. Apps and domains remain visible."
                ))
            Divider()
            heading(lang("网络与隐私", "Network privacy"))
            if m.snapshot.link.ssid.isEmpty && m.snapshot.link.label.contains("Wi-Fi") {
                Button(lang("允许读取 Wi-Fi 名称", "Allow Wi-Fi name access")) { WifiConsent.shared.ask() }
                tip(
                    lang(
                        "macOS 可能要求定位授权。本工具不请求设备坐标。",
                        "macOS may ask for location access. ViaGlance never requests coordinates."))
            }
            Toggle(lang("不额外查询海外城市", "Skip the extra global city lookup"), isOn: $skipGeo)
            tip(
                lang(
                    "归属地由 IP 检测结果估算，海外城市查询由 ipwho.is 提供。修改后下轮生效。自检仅对你勾选的内置目标建立连接，不登录或读取页面。",
                    "IP locations are approximate. Changes to the ipwho.is lookup take effect on the next check. Route Check connects to selected services without signing in or reading pages."
                ))
        }
    }
    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "globe").foregroundColor(.ocean)
                Text(lang("语言", "Language")).font(face(13, .semibold))
                Picker("Language", selection: $m.language) {
                    Text(lang("跟随系统", "System")).tag(AppLanguage.system)
                    Text("简体中文").tag(AppLanguage.zh)
                    Text("English").tag(AppLanguage.en)
                }.labelsHidden().pickerStyle(.menu).frame(width: 154)
            }
            Picker("", selection: $m.settingsTab) {
                Text(d.narrow ? lang("关注", "Pins") : lang("关注网站", "Pinned sites")).tag(0)
                Text(d.narrow ? lang("刷新", "Timer") : lang("刷新显示", "Refresh")).tag(1)
                Text(d.narrow ? lang("出口", "Exit IP") : lang("出口核对", "Verify IP")).tag(2)
                Text(lang("隐私", "Privacy")).tag(3)
            }.pickerStyle(.segmented).controlSize(d.narrow ? .small : .regular).labelsHidden().frame(
                width: min(d.available - 12, d.narrow ? 312 : 460))
            ScrollView {
                VStack(alignment: .leading) {
                    switch m.settingsTab {
                    case 1: refreshPage
                    case 2: exitPage
                    case 3: privacy
                    default: watches
                    }
                }.padding(d.narrow ? 10 : 18).frame(maxWidth: 664, alignment: .leading).background(
                    Color.white, in: RoundedRectangle(cornerRadius: 15)
                )
                .frame(maxWidth: .infinity).padding(.bottom, 12)
            }.id(m.settingsTab)
        }.padding(.top, 14).padding(.horizontal, d.margin).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(0xf4f7fc))
    }
}
struct CheckPage: View {
    @ObservedObject var m: Meter
    let d: LayoutSize
    var live: Snapshot { m.snapshot }
    var report: Report? { m.activeReport }
    var ready: Bool { live.connected && !live.needsFixed && !m.selected.isEmpty && !m.testing }
    func cardText(_ cn: Bool) -> String {
        let group = report?.readings.filter { checkerHosts.prefix(2).contains($0.site) == cn }
        let check = group.flatMap { $0.isEmpty ? nil : Verdict(list: $0) } ?? (cn ? live.cn : live.away)
        return check.complete ? m.masked(check.unique!) : lang("待核对", "Unverified")
    }
    var summaryCards: [InfoCard] {
        let node = live.config
        let label =
            live.connected
            ? node.isFixed || node.mode == "global" ? relayTitle(node.relay) : lang("按规则分流", "Rule-based")
            : lang("未连接", "Offline")
        return [
            InfoCard(
                title: lang("当前中转", "Relay"), symbol: "arrow.triangle.branch", color: .iris,
                bg: Color(0xf1edff), address: m.hidden ? lang("已隐藏", "Hidden") : label,
                caption: tr(node.selection)),
            InfoCard(
                title: live.fixed ? lang("国内直连", "CN direct") : lang("国内检测", "China check"), symbol: "house",
                color: .sea, bg: Color(0xe4faf0), address: cardText(true),
                caption: lang("最近核对", "Latest check")),
            InfoCard(
                title: lang("海外出口", "Global exit"), symbol: "globe", color: .ocean, bg: Color(0xe6efff),
                address: cardText(false), caption: lang("最近核对", "Latest check")),
        ]
    }
    func route(_ r: RouteResult?) -> String {
        guard let r = r else { return "—" }
        if r.route == .fixed { return m.hidden ? lang("固定线路", "Fixed exit") : relayTitle(r.basis) + " → 209" }
        if r.route == .other { return "—" }
        if r.route == .direct && live.fixed { return lang("国内直连", "CN direct") }
        return tr(r.route.rawValue)
    }
    func targetRow(_ t: Target) -> some View {
        let busy = m.checkingIDs.contains(t.id)
        let r = busy ? nil : report?.results[t.id]
        let color: Color = r == nil ? .soft : r!.severity == 2 ? .danger : r!.severity == 1 ? .amber : .sea
        let mark = VStack(alignment: d.small ? .trailing : .leading, spacing: 2) {
            Text(busy ? lang("检测中…", "Checking…") : r.map { tr($0.status) } ?? lang("未检测", "Not checked"))
                .font(face(12, .semibold)).foregroundColor(color).lineLimit(1).minimumScaleFactor(0.76)
            if !busy, let date = report?.date(t.id) {
                Text(timeOf(date)).font(face(10)).foregroundColor(.soft)
            }
        }
        let ip = Text(r?.ip.map { m.masked($0) } ?? "—").font(digits(13)).lineLimit(1).minimumScaleFactor(
            0.65)
        let path = Text(route(r)).lineLimit(1).truncationMode(.middle).font(face(12, .semibold))
            .foregroundColor(r?.route == .direct ? .sea : .ocean)
        return HStack(spacing: 7) {
            Toggle(
                "",
                isOn: Binding(
                    get: { m.selected.contains(t.id) },
                    set: { yes in
                        if yes { m.selected.insert(t.id) } else { m.selected.remove(t.id) }
                        m.testMessage = ""
                    })
            ).labelsHidden().toggleStyle(.checkbox).disabled(m.testing).accessibilityLabel(tr(t.title))
            if !d.tiny { Identity(name: t.title, size: 26) }
            VStack(alignment: .leading, spacing: 2) {
                Text(tr(t.title)).font(face(14, .semibold)).lineLimit(1)
                Text(t.host).font(face(11)).foregroundColor(.soft).lineLimit(1).truncationMode(.middle)
                if d.small { path }
            }.frame(maxWidth: .infinity, alignment: .leading)
            if d.small {
                VStack(alignment: .trailing, spacing: 4) {
                    ip
                    mark
                }.frame(width: 134, alignment: .trailing)
            } else {
                path.frame(width: d.route + 16, alignment: .leading)
                ip.frame(width: d.exit, alignment: .leading)
                mark.frame(width: 93, alignment: .leading)
            }
            SingleCheck(m: m, target: t)
        }.padding(.horizontal, 6).frame(minHeight: d.small ? 71 : 54)
            .background(
                m.watch.saved.contains(where: { $0.id == t.favorite?.id }) ? Color(0xfffbf1) : Color.clear)
    }
    var body: some View {
        ScrollViewReader { scroller in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(lang("线路自检", "Route Check")).font(face(d.narrow ? 18 : 21, .bold)).lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Spacer()
                        Button {
                            m.startTest()
                        } label: {
                            Label(
                                m.testing ? lang("自检中…", "Checking…") : lang("检测所选", "Check Selected"),
                                systemImage: "play.fill"
                            ).padding(.horizontal, 8).padding(.vertical, 3)
                        }.buttonStyle(.borderedProminent).disabled(!ready)
                    }
                    Text(
                        live.needsFixed
                            ? lang("固定线路尚未就绪，已暂停检测", "Checks paused until the fixed route is ready")
                            : !live.connected
                                ? lang(
                                    "请先连接兼容的 Clash Verge",
                                    "Connect to a compatible Clash Verge Rev instance first")
                                : lang(
                                    "每行可单独检测，无需勾选。只建立加密连接，不登录账号。",
                                    "Check one site directly or select several. Tests use encrypted connections without signing in."
                                )
                    ).font(face(12)).foregroundColor(.soft)
                    CardSet(size: d, cards: summaryCards)
                    HStack(spacing: 7) {
                        if !d.small { Text(lang("检测网站", "Sites")).font(face(16, .bold)) }
                        Button {
                            m.chooseSaved()
                        } label: {
                            Label(lang("选择已关注", "Select Pins"), systemImage: "star")
                        }
                        Button(
                            m.selected.count == Target.supported.count
                                ? lang("清空", "Clear") : lang("全选", "Select All")
                        ) {
                            m.selected =
                                m.selected.count == Target.supported.count
                                ? [] : Set(Target.supported.map(\.id))
                            m.testMessage = ""
                        }
                        Spacer(minLength: 1)
                        Text(lang("已选 \(m.selected.count) 项", "\(m.selected.count) selected")).font(face(12))
                            .foregroundColor(.soft)
                    }.disabled(m.testing)
                    if !m.testMessage.isEmpty {
                        Text(m.displayMessage).font(face(12)).foregroundColor(.ocean)
                    }
                    if let value = report {
                        let count = value.results.values.filter { $0.severity != 0 }.count
                        Text(
                            lang(
                                "各项以行内时间为准   ·   已测 \(value.results.count) 项，\(count) 项待核对",
                                "\(value.results.count) checked · \(count) need review · See each row for its check time"
                            )
                        ).font(face(12)).foregroundColor(count == 0 ? .sea : .amber)
                    }
                    if !d.small {
                        HStack(spacing: 7) {
                            Text(lang("网站或服务", "Site or service")).frame(
                                maxWidth: .infinity, alignment: .leading)
                            Text(lang("实际线路", "Route")).frame(width: d.route + 16, alignment: .leading)
                            Text(lang("推断出口 IP", "Estimated IP")).frame(width: d.exit, alignment: .leading)
                            Text(lang("检测结果", "Result")).frame(width: 93, alignment: .leading)
                            Text(lang("单项", "Test")).frame(width: 51)
                        }.font(face(12, .semibold)).padding(8).background(
                            Color(0xeef2f7), in: RoundedRectangle(cornerRadius: 7))
                    }
                    LazyVStack(spacing: 0) {
                        ForEach(m.orderedTargets) { t in
                            targetRow(t).id(t.id)
                            Divider()
                        }
                    }
                }.padding(.vertical, 14)
            }.padding(.horizontal, d.margin)
                .onAppear {
                    if let key = m.focusID {
                        DispatchQueue.main.async {
                            scroller.scrollTo(key, anchor: .center)
                            m.focusID = nil
                        }
                    }
                }
        }
    }
}
