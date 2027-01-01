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
        }.buttonStyle(.plain).help((saved ? "取消关注 " : "关注并置顶 ") + favorite.display)
            .accessibilityLabel((saved ? "取消关注 " : "关注 ") + favorite.display)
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
            Text(busy ? "检测中" : m.activeReport?.results[target.id] == nil ? "检测" : "复测")
                .font(face(12, .semibold)).lineLimit(1).frame(width: 51, height: 27)
                .foregroundColor(enabled || busy ? .ocean : .soft)
                .background(Color.ocean.opacity(0.09), in: RoundedRectangle(cornerRadius: 7))
        }.buttonStyle(.plain).disabled(!enabled)
            .help("只检测 " + target.title + " · " + target.host)
            .accessibilityLabel("单独检测 " + target.title)
    }
}
struct Inactive: View {
    let f: Favorite
    @ObservedObject var m: Meter
    var body: some View {
        HStack(spacing: 7) {
            WatchStar(favorite: f, m: m)
            Identity(name: f.display, size: 25)
            Text(f.display).font(face(14, .semibold)).lineLimit(1).truncationMode(.middle)
            Spacer(minLength: 0)
            Text("暂无活动").font(face(12)).foregroundColor(.soft)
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
                Text(f.display).font(face(14, .semibold)).lineLimit(1)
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
                .disabled(m.watch.saved.first == f).help("上移")
                Button {
                    m.move(f, 1)
                } label: {
                    Image(systemName: "arrow.down").frame(width: 21, height: 22)
                }
                .disabled(m.watch.saved.last == f).help("下移")
            } else {
                Button("关注") { m.star(f) }.buttonStyle(.bordered)
            }
        }.padding(.horizontal, 9).frame(height: 49).background(
            selected ? Color(0xfffbef) : Color(0xf6f8fc), in: RoundedRectangle(cornerRadius: 10))
    }
    var watches: some View {
        VStack(alignment: .leading, spacing: 10) {
            heading("关注网站 · " + String(m.watch.saved.count))
            tip("点星标置顶，按箭头调整顺序。名单只保存在这台 Mac。已关注的网站不会自动发起检测。")
            TextField("搜索服务或输入域名", text: $q).textFieldStyle(.roundedBorder).controlSize(.large)
            ForEach(m.watch.saved.filter { $0.matches(q) }) { f in service(f, true) }
            heading("添加关注").padding(.top, 5)
            let typed = Favorite.fromHost(q)
            if let typed = typed, typed.id.hasPrefix("s:"), !m.watch.saved.contains(typed), !typed.matches(q)
            {
                service(typed, false)
            }
            if let typed = typed, typed.id.hasPrefix("d:"), !m.watch.saved.contains(typed) {
                service(typed, false)
                tip("自定义域名只在实时访问中置顶，线路自检限内置服务。")
            }
            let options = Favorite.catalog.filter { !m.watch.saved.contains($0) && $0.matches(q) }
            if options.isEmpty && typed == nil { tip("没有匹配的服务。也可从实时访问列表点星标添加。") }
            LazyVStack(spacing: 6) { ForEach(options) { f in service(f, false) } }
        }
    }
    var refreshPage: some View {
        VStack(alignment: .leading, spacing: 14) {
            heading("公网出口检测")
            Picker("复查间隔", selection: $delay) {
                Text("30 秒").tag(30)
                Text("1 分钟").tag(60)
                Text("3 分钟").tag(180)
                Text("不定时复查").tag(0)
            }
            tip("接入 Clash 后，启动和切换线路时都重新核对。此间隔不影响实时流量，也不会自动运行网站自检。")
            Divider()
            heading("访问列表")
            Picker("记录保留", selection: $minutes) {
                ForEach([1, 3, 5, 10], id: \.self) { n in Text("\(n) 分钟").tag(n) }
            }
            tip("记录只在内存中短暂保留，关闭应用清空。关注名单另行保存。")
            Divider()
            heading("图表说明")
            tip("曲线为最近 60 秒内合计传输速度。国内、海外响应时间为各组检测站较快的一次 HTTPS 请求耗时，包含建连时间。")
        }
    }
    var exitPage: some View {
        VStack(alignment: .leading, spacing: 14) {
            heading("核对海外公网地址")
            Badge(
                title: m.reference.isEmpty ? "尚未设置" : savedNote ? "已更新比对指纹" : "本机已设置对照地址",
                color: m.reference.isEmpty ? .amber : .sea)
            SecureField("输入你信任的完整公网 IP", text: $v).textFieldStyle(.roundedBorder)
            HStack {
                Button("保存对照地址") {
                    m.setReference(v)
                    v = ""
                    savedNote = true
                }.disabled(!validIP(v)).buttonStyle(.borderedProminent)
                if !m.reference.isEmpty { Button("取消对照") { askDelete = true } }
            }.confirmationDialog("取消后将不再比对指定 IP", isPresented: $askDelete, titleVisibility: .visible) {
                Button("取消对照", role: .destructive) {
                    m.setReference("")
                    savedNote = false
                }
                Button("保留", role: .cancel) {}
            }
            tip("两个海外检测站都匹配完整地址才会显示通过。本机仅保存对照地址指纹。")
            Divider()
            Toggle("仅在固定 209 规则生效时检测", isOn: $protectedCheck)
            tip("只适用于专用配置。该选项只限制本工具的请求，不控制其他应用。")
        }
    }
    var privacy: some View {
        VStack(alignment: .leading, spacing: 14) {
            heading("地址显示")
            Toggle("隐藏 IP", isOn: Binding(get: { m.hidden }, set: { if $0 != m.hidden { m.toggleHide() } }))
            Picker("眼睛按钮的遮挡方式", selection: Binding(get: { m.partial }, set: { m.masking($0) })) {
                Text("全部隐藏").tag(false)
                Text("只遮中间两段").tag(true)
            }.pickerStyle(.radioGroup)
            Text(m.partial ? "203.•••.•••.28" : "•••.•••.•••.•••").font(digits(17)).foregroundColor(.ocean)
            tip("遮挡时节点名称、位置和 Wi-Fi 名称也会隐藏。IPv6 地址始终全遮。应用名和域名仍可见。")
            Divider()
            heading("网络与隐私")
            if m.snapshot.link.ssid.isEmpty && m.snapshot.link.label.contains("Wi-Fi") {
                Button("允许读取 Wi-Fi 名称") { WifiConsent.shared.ask() }
                tip("macOS 可能要求定位授权。本工具不请求设备坐标。")
            }
            Toggle("不额外查询海外城市", isOn: $skipGeo)
            tip("归属地由 IP 检测结果估算，海外城市查询由 ipwho.is 提供。修改后下轮生效。自检仅对你勾选的内置目标建立连接，不登录或读取页面。")
        }
    }
    var body: some View {
        VStack(spacing: 10) {
            Picker("", selection: $m.settingsTab) {
                Text(d.narrow ? "关注" : "关注网站").tag(0)
                Text(d.narrow ? "刷新" : "刷新显示").tag(1)
                Text(d.narrow ? "出口" : "出口核对").tag(2)
                Text("隐私").tag(3)
            }.pickerStyle(.segmented).labelsHidden().frame(width: min(d.available - 12, d.narrow ? 294 : 432))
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
        return check.complete ? m.masked(check.unique!) : "待核对"
    }
    var summaryCards: [InfoCard] {
        let node = live.config
        let label =
            live.connected ? node.isFixed || node.mode == "global" ? cleanRelay(node.relay) : "按规则分流" : "未连接"
        return [
            InfoCard(
                title: "当前中转", symbol: "arrow.triangle.branch", color: .iris, bg: Color(0xf1edff),
                address: m.hidden ? "已隐藏" : label, caption: node.selection),
            InfoCard(
                title: live.fixed ? "国内直连" : "国内检测", symbol: "house", color: .sea, bg: Color(0xe4faf0),
                address: cardText(true), caption: "最近核对"),
            InfoCard(
                title: "海外出口", symbol: "globe", color: .ocean, bg: Color(0xe6efff), address: cardText(false),
                caption: "最近核对"),
        ]
    }
    func route(_ r: RouteResult?) -> String {
        guard let r = r else { return "—" }
        if r.route == .fixed { return m.hidden ? "固定线路" : cleanRelay(r.basis) + " → 209" }
        if r.route == .other { return "—" }
        if r.route == .direct && live.fixed { return "国内直连" }
        return r.route.rawValue
    }
    func targetRow(_ t: Target) -> some View {
        let busy = m.checkingIDs.contains(t.id)
        let r = busy ? nil : report?.results[t.id]
        let color: Color = r == nil ? .soft : r!.severity == 2 ? .danger : r!.severity == 1 ? .amber : .sea
        let mark = VStack(alignment: d.small ? .trailing : .leading, spacing: 2) {
            Text(busy ? "检测中…" : r?.status ?? "未检测").font(face(12, .semibold)).foregroundColor(color)
                .lineLimit(1).minimumScaleFactor(0.76)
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
            ).labelsHidden().toggleStyle(.checkbox).disabled(m.testing).accessibilityLabel(t.title)
            if !d.tiny { Identity(name: t.title, size: 26) }
            VStack(alignment: .leading, spacing: 2) {
                Text(t.title).font(face(14, .semibold)).lineLimit(1)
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
                        Text("线路自检").font(face(d.narrow ? 18 : 21, .bold))
                        Spacer()
                        Button {
                            m.startTest()
                        } label: {
                            Label(m.testing ? "自检中…" : "检测所选", systemImage: "play.fill").padding(
                                .horizontal, 8
                            ).padding(.vertical, 3)
                        }.buttonStyle(.borderedProminent).disabled(!ready)
                    }
                    Text(
                        live.needsFixed
                            ? "固定线路尚未就绪，已暂停检测"
                            : !live.connected ? "请先连接兼容的 Clash Verge" : "每行可单独检测，无需勾选。只建立加密连接，不登录账号。"
                    ).font(face(12)).foregroundColor(.soft)
                    CardSet(size: d, cards: summaryCards)
                    HStack(spacing: 7) {
                        if !d.narrow { Text("检测网站").font(face(16, .bold)) }
                        Button {
                            m.chooseSaved()
                        } label: {
                            Label("选择已关注", systemImage: "star")
                        }
                        Button(m.selected.count == Target.supported.count ? "清空" : "全选") {
                            m.selected =
                                m.selected.count == Target.supported.count
                                ? [] : Set(Target.supported.map(\.id))
                            m.testMessage = ""
                        }
                        Spacer(minLength: 1)
                        Text("已选 \(m.selected.count) 项").font(face(12)).foregroundColor(.soft)
                    }.disabled(m.testing)
                    if !m.testMessage.isEmpty { Text(m.testMessage).font(face(12)).foregroundColor(.ocean) }
                    if let value = report {
                        let count = value.results.values.filter { $0.severity != 0 }.count
                        Text("各项以行内时间为准   ·   已测 \(value.results.count) 项，\(count) 项待核对").font(face(12))
                            .foregroundColor(count == 0 ? .sea : .amber)
                    }
                    if !d.small {
                        HStack(spacing: 7) {
                            Text("网站或服务").frame(maxWidth: .infinity, alignment: .leading)
                            Text("实际线路").frame(width: d.route + 16, alignment: .leading)
                            Text("推断出口 IP").frame(width: d.exit, alignment: .leading)
                            Text("检测结果").frame(width: 93, alignment: .leading)
                            Text("单项").frame(width: 51)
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
