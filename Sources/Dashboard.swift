import AppKit
import CoreLocation
import SwiftUI

final class WifiConsent: NSObject, CLLocationManagerDelegate {
    static let shared = WifiConsent()
    private let manager = CLLocationManager()
    func ask() {
        manager.delegate = self
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else if manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted {
            if let url = URL(
                string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices")
            {
                NSWorkspace.shared.open(url)
            }
        }
    }
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {}
}

struct ColumnBar: View {
    var dims: LayoutSize
    var showCheck: Bool
    var body: some View {
        HStack(spacing: dims.gap) {
            Text(lang("网站或服务", "Site or service")).frame(maxWidth: .infinity, alignment: .leading)
            Text(lang("来自应用", "App")).frame(width: dims.source, alignment: .leading)
            Text(lang("访问线路", "Route")).frame(width: dims.route, alignment: .leading)
            Text(lang("出口 IP", "Est. exit IP")).frame(width: dims.exit, alignment: .leading)
            Color.clear.frame(width: showCheck ? 70 : 14, height: 1)
        }.font(face(13, .semibold)).padding(.horizontal, dims.inset).frame(height: dims.medium ? 32 : 38)
            .background(Color(0xeef2f7))
    }
}
struct VisitRow: View {
    var dims: LayoutSize
    var item: Visit
    @ObservedObject var m: Meter
    var s: Snapshot { m.snapshot }
    var expanded: Bool { m.opened == item.groupKey }
    var address: String? { s.address(for: item) }
    var hasMatch: Bool { s.away.covers(item.route, item.id.via) && s.away.matched(m.reference) }
    var wrong: Bool { s.away.covers(item.route, item.id.via) && s.away.wrong(m.reference) }
    var routeName: String {
        if wrong { return lang("地址异常", "Mismatch") }
        if item.route == .direct && s.cn.china && s.cn.covers(item.route, item.id.via) {
            return lang("国内直连", "CN direct")
        }
        if s.fixed && item.route == .fixed && hasMatch && address?.hasPrefix("209.") == true {
            return lang("美国 209", "US 209")
        }
        return tr(item.route.rawValue)
    }
    var tint: Color {
        if wrong { return .danger }
        switch item.route {
        case .direct: return .sea
        case .fixed, .proxy: return .ocean
        default: return .soft
        }
    }
    var detail: String {
        let name = relayTitle(item.id.via)
        if item.route == .direct { return lang("本地直连", "Direct connection") }
        if item.route == .fixed {
            return (m.hidden ? lang("中转线路", "Relay") : name) + " → "
                + (hasMatch ? routeName : lang("固定节点", "Fixed exit"))
        }
        if item.route == .proxy { return m.hidden ? lang("代理", "Proxy") : name }
        return tr(item.route.rawValue)
    }
    var plainIP: Bool { validIP(item.host) }
    var hostLabel: String { m.hidden && plainIP ? lang("地址已隐藏", "Hidden address") : item.host }
    var displayName: String {
        if item.name == item.host { return item.host }
        return tr(item.name)
    }
    var subtitle: some View {
        HStack(spacing: 4) {
            Text(hostLabel).lineLimit(1).truncationMode(.middle)
            if !item.domains.isEmpty { Text("+\(item.domains.count)").foregroundColor(.ocean) }
        }.foregroundColor(.soft).font(face(12))
    }
    var ipLabel: some View {
        Text(
            address.map { m.masked($0) }
                ?? (item.route == .lan || item.route == .block ? "—" : lang("待核对", "Unverified"))
        )
        .font(digits(dims.medium ? 13 : 14)).foregroundColor(address == nil ? .soft : wrong ? .danger : .ink)
        .lineLimit(1).minimumScaleFactor(0.60)
    }
    var caret: some View {
        Image(systemName: expanded ? "chevron.down" : "chevron.right").font(face(11, .bold)).foregroundColor(
            .soft
        ).frame(width: 14)
    }
    var fullRow: some View {
        HStack(spacing: dims.gap) {
            HStack(spacing: dims.gap) {
                Identity(name: item.name, size: dims.medium ? 28 : 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(displayName).font(face(dims.medium ? 14 : 15, .semibold)).lineLimit(1)
                        .truncationMode(.middle)
                    if item.name != item.host { subtitle }
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 6) {
                Identity(name: item.app, path: item.appPath, size: dims.medium ? 20 : 24)
                Text(tr(item.app)).font(face(13)).lineLimit(1).truncationMode(.tail)
            }.frame(width: dims.source, alignment: .leading)
            Badge(title: routeName, color: tint).frame(width: dims.route, alignment: .leading)
            ipLabel.frame(width: dims.exit, alignment: .leading)
            caret
        }.frame(minHeight: dims.medium ? 48 : 54)
    }
    var smallRow: some View {
        HStack(spacing: 7) {
            if !dims.tiny { Identity(name: item.name, size: 28) }
            VStack(alignment: .leading, spacing: 3) {
                Text(displayName).font(face(14, .semibold)).lineLimit(1).truncationMode(.middle)
                if item.name != item.host { subtitle }
                HStack(spacing: 4) {
                    Identity(name: item.app, path: item.appPath, size: 15)
                    Text(tr(item.app)).font(face(11)).lineLimit(1).foregroundColor(.soft)
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 4) {
                Badge(title: routeName, color: tint)
                ipLabel
            }.frame(width: 137, alignment: .trailing)
            caret
        }.padding(.vertical, 7)
    }
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                if let fav = item.favorite {
                    WatchStar(favorite: fav, m: m).padding(.leading, 5)
                } else {
                    Color.clear.frame(width: 29, height: 20)
                }
                Button {
                    m.opened = expanded ? nil : item.groupKey
                } label: {
                    Group { if dims.small { smallRow } else { fullRow } }
                        .padding(.horizontal, dims.inset).contentShape(Rectangle())
                }.buttonStyle(.plain)
                if let fav = item.favorite, m.watch.saved.contains(fav),
                    let t = Target.supported.first(where: { $0.favorite == fav })
                {
                    SingleCheck(m: m, target: t, jump: true).padding(.trailing, 5)
                } else if !dims.small && !m.watch.saved.isEmpty {
                    Color.clear.frame(width: 56, height: 1)
                }
            }.background(
                item.favorite.map { m.watch.saved.contains($0) } == true ? Color(0xfffbf1) : Color.clear)
            if expanded {
                VStack(alignment: .leading, spacing: 5) {
                    Text(([hostLabel] + item.domains).joined(separator: "   ·   ")).font(face(12))
                        .foregroundColor(.soft)
                        .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                    Text(
                        detail + "   ·   "
                            + (item.initial
                                ? lang("打开时已连接 ", "Already active at ") : lang("活动 ", "Active at "))
                            + timeOf(item.touched)
                    )
                    .font(face(12, .semibold)).fixedSize(horizontal: false, vertical: true)
                    Text("↓ " + volume(Double(item.down)) + "      ↑ " + volume(Double(item.up))).font(
                        face(12))
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 10).padding(
                    .vertical, 8
                )
                .background(Color.ocean.opacity(0.07), in: RoundedRectangle(cornerRadius: 9))
                .padding(.horizontal, dims.inset).padding(.bottom, 8)
                .help(
                    lang(
                        "流量包含首次观察时连接已有的计数。时间为本工具观察时间。",
                        "Totals include data transferred before first observation. Times show observations in ViaGlance."
                    ))
            }
            Divider().padding(.horizontal, dims.inset)
        }
    }
}
struct Dashboard: View {
    @ObservedObject var m: Meter
    @AppStorage("historyMinutes") private var minutes = 3
    var s: Snapshot { m.snapshot }
    var status: (String, Color) {
        if s.checking || s.pending { return (lang("检测中", "Checking"), .ocean) }
        if s.away.wrong(m.reference) || s.away.conflict { return (lang("地址不同", "Mismatch"), .danger) }
        if !s.away.complete { return (lang("待确认", "Pending"), .amber) }
        return s.away.matched(m.reference)
            ? (lang("地址匹配", "Match"), .sea) : (lang("两站一致", "IPs agree"), .ocean)
    }
    func display(_ verdict: Verdict) -> String {
        if s.pending || s.checking { return lang("检测中…", "Checking…") }
        if verdict.conflict { return lang("结果不同", "Conflicting IPs") }
        if let ip = verdict.unique { return m.masked(ip) }
        return s.validAt == nil ? lang("未检测", "Not checked") : lang("待确认", "Pending")
    }
    var mainNode: String {
        guard s.connected else { return lang("未连接", "Offline") }
        if m.hidden { return lang("已隐藏", "Hidden") }
        if s.config.mode == "direct" { return lang("全局直连", "Direct only") }
        if s.config.mode == "rule" && !s.fixed { return lang("按规则分流", "Rule-based") }
        if s.config.relay.isEmpty || s.config.relay == "GLOBAL" { return lang("待确认", "Pending") }
        return relayTitle(s.config.relay)
    }
    var choice: String {
        if !s.connected { return lang("未接入 Clash Verge", "Clash Verge unavailable") }
        if s.config.mode == "rule" && !s.fixed { return lang("实际节点见下方连接", "See routes in the list") }
        return "Clash · " + tr(s.config.selection)
    }
    var caption: String {
        if s.away.wrong(m.reference) { return lang("与对照地址不同，请核实", "Check the expected address") }
        if s.needsFixed { return lang("已暂停公网检查", "IP checks paused") }
        if m.hidden { return lang("地区已隐藏", "Location hidden") }
        if !s.away.location.isEmpty { return placeTitle(s.away.location) }
        if s.checking || s.pending { return lang("正在核对归属地", "Looking up location…") }
        if s.away.route == .direct { return lang("海外检测站 · 直连", "Global check · Direct") }
        return lang("未确认归属地", "Location unknown")
    }
    var domesticCaption: String {
        if m.hidden { return lang("地区已隐藏", "Location hidden") }
        if !s.cn.location.isEmpty { return placeTitle(s.cn.location) }
        if s.checking || s.pending { return lang("正在核对归属地", "Looking up location…") }
        return s.cn.route == .proxy || s.cn.route == .fixed
            ? lang("国内检测站 · 代理", "China check · Proxy") : lang("未确认归属地", "Location unknown")
    }
    var info: String {
        if s.needsFixed {
            return lang(
                "固定出口配置未就绪，已暂停公网检测。请检查 Clash Verge 和规则模式。",
                "Checks paused. Verify the fixed exit profile and Rule mode in Clash Verge.")
        }
        if !s.connected {
            return lang(
                "基础模式只测系统网络。网站分流需要本机 Clash Verge 连接记录。",
                "Basic mode checks the system network. Per-site routes require Clash Verge Rev.")
        }
        if s.away.wrong(m.reference) {
            return lang(
                "海外公网出口与对照地址不符，请暂停需要固定出口的操作。",
                "Unexpected global IP. Pause any activity that needs the expected address.")
        }
        if s.cn.conflict || s.away.conflict {
            return lang(
                "同组检测结果不一致，暂不推断该组的出口。", "The IP checks disagree. No address is shown for the affected routes."
            )
        }
        if s.pending || s.checking {
            return lang(
                "正在核对出口，尚未确认的地址不会显示在列表中。",
                "Checking public IPs. Only verified routes will show an estimated address.")
        }
        if !s.cn.complete || !s.away.complete {
            return lang(
                "部分检测未完成，单站结果仅供参考。请点“刷新全部”重试。",
                "Some checks failed. A single result is tentative. Try Refresh All.")
        }
        if s.fixed && !s.config.tun {
            return lang("虚拟网卡未启用，可能有部分应用不经过 Clash。", "TUN is off. Some apps may connect outside Clash.")
        }
        return lang(
            "出口 IP 按连接线路和最近实测结果推断。记录保留 \(minutes) 分钟。",
            "IPs are estimated from observed routes and recent checks. History lasts \(minutes) min.")
    }
    var cards: [InfoCard] {
        [
            InfoCard(
                title: lang("当前中转", "Relay"), symbol: "arrow.triangle.branch", color: .iris,
                bg: Color(0xf1edff), address: mainNode, caption: choice),
            InfoCard(
                title: s.fixed || (s.connected && s.cn.route == .direct)
                    ? lang("国内直连", "CN direct") : lang("国内检测", "China check"), symbol: "house", color: .sea,
                bg: Color(0xe4faf0), address: display(s.cn), caption: domesticCaption,
                status: s.validAt != nil && !s.cn.complete ? lang("待确认", "Pending") : "", tint: .amber),
            InfoCard(
                title: lang("海外出口", "Global exit"), symbol: "globe", color: .ocean, bg: Color(0xe6efff),
                address: display(s.away), caption: caption, status: status.0, tint: status.1),
        ]
    }
    var networkName: String {
        m.hidden
            ? lang("网络已隐藏", "Network hidden")
            : s.link.ssid.isEmpty
                ? tr(s.link.label).replacingOccurrences(
                    of: "有线或其他网络 · ", with: lang("有线或其他网络 · ", "Wired or other · ")) : s.link.label
    }
    var eye: some View {
        Button {
            m.toggleHide()
        } label: {
            Image(systemName: m.hidden ? "eye.slash.fill" : "eye").font(face(16, .semibold))
                .frame(width: 32, height: 30).foregroundColor(m.hidden ? Color.ocean : .ink)
                .background(Color(0xeff4fc), in: RoundedRectangle(cornerRadius: 8))
        }.buttonStyle(.plain).help(m.hidden ? lang("显示 IP", "Show IP") : lang("隐藏 IP", "Hide IP"))
            .accessibilityLabel(m.hidden ? lang("显示 IP", "Show IP") : lang("隐藏 IP", "Hide IP"))
            .keyboardShortcut("h", modifiers: [.command, .shift])
    }
    func pages(_ d: LayoutSize) -> some View {
        Picker("", selection: $m.page) {
            Text(lang("实时访问", "Live")).tag(0)
            Text(lang("线路自检", "Route Check")).tag(1)
            Text(lang("设置", "Settings")).tag(2)
        }.pickerStyle(.segmented).labelsHidden().frame(width: d.narrow ? 270 : 295)
    }
    func titleStrip(_ d: LayoutSize) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                if !d.narrow {
                    Image(systemName: "arrow.triangle.branch").font(face(16, .bold)).foregroundColor(.white)
                        .frame(width: 29, height: 29).background(
                            Color.ocean, in: RoundedRectangle(cornerRadius: 8))
                }
                Text("ViaGlance").font(face(d.narrow ? 15 : d.medium ? 18 : 21, .bold)).lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 1)
                if d.width >= 725 {
                    pages(d)
                    Spacer(minLength: 1)
                }
                if d.width >= 980 && m.page == 0, let date = s.validAt {
                    Text(lang("上次检测 ", "Checked ") + timeOf(date)).font(face(12)).foregroundColor(.soft)
                        .fixedSize()
                }
                if d.width >= 1060 && m.page == 0 {
                    HStack(spacing: 5) {
                        Circle().fill(s.connected ? Color(0x10b976) : Color.amber).frame(width: 8, height: 8)
                        Text(s.connected ? lang("自动刷新", "Live updates") : lang("基础模式", "Basic mode")).font(
                            face(12))
                    }.fixedSize()
                }
                eye
                if m.page == 0 {
                    Button {
                        m.refresh()
                    } label: {
                        Label(
                            s.checking
                                ? lang("检测中", "Checking")
                                : d.tiny ? lang("刷新", "Refresh") : lang("刷新全部", "Refresh All"),
                            systemImage: "arrow.clockwise"
                        )
                        .font(face(d.narrow ? 12 : 14, .semibold)).foregroundColor(.ocean)
                        .padding(.horizontal, d.narrow ? 7 : 10).padding(.vertical, 7)
                        .background(Color.ocean.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
                    }.buttonStyle(.plain).disabled(s.checking).keyboardShortcut("r", modifiers: .command)
                }
            }.padding(.leading, 81).padding(.trailing, d.margin).frame(height: d.titleHeight)
            if d.width < 725 { pages(d).padding(.bottom, 6) }
        }
    }
    var networkBadge: some View {
        Button {
            m.preferences(3)
        } label: {
            Label(networkName, systemImage: s.link.device.isEmpty ? "network" : "wifi")
                .font(face(11)).lineLimit(1).truncationMode(.middle).foregroundColor(.soft)
        }.buttonStyle(.plain).help(networkName)
    }
    func filters(_ d: LayoutSize) -> some View {
        VStack(spacing: 7) {
            HStack(spacing: d.narrow ? 6 : 12) {
                if !d.small {
                    Text(lang("最近访问", "Recent")).font(face(d.medium ? 16 : 21, .bold)).lineLimit(1)
                }
                Button {
                    m.preferences(0)
                } label: {
                    Label(
                        m.watch.saved.isEmpty
                            ? lang("关注", "Pins")
                            : lang("关注 \(m.watch.saved.count)", "Pins \(m.watch.saved.count)"),
                        systemImage: "star.fill"
                    )
                    .font(face(12, .semibold)).foregroundColor(.amber)
                }.help(lang("管理关注网站和顺序", "Manage and reorder pinned sites"))
                if d.narrow { Spacer(minLength: 0) }
                Picker("", selection: $m.filter) {
                    Text(lang("全部", "All")).tag(0)
                    Text(lang("直连", "Direct")).tag(1)
                    Text(lang("代理", "Proxy")).tag(2)
                }
                .pickerStyle(.segmented).labelsHidden().frame(width: d.medium ? 170 : 184)
                if !d.narrow {
                    Spacer(minLength: 2)
                    search.frame(width: min(263, d.width * 0.29))
                }
            }
            if d.narrow { search }
        }.padding(.vertical, d.narrow ? 1 : 5)
    }
    var search: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundColor(.soft)
            TextField(lang("搜索网站或应用", "Search sites or apps"), text: $m.query).textFieldStyle(.plain).font(
                face(13))
            if !m.query.isEmpty {
                Button {
                    m.query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundColor(.soft)
                }.buttonStyle(.plain)
            }
        }.padding(.horizontal, 10).frame(height: 30)
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color(0xcfd8e4)))
    }
    func footer(_ d: LayoutSize) -> some View {
        HStack(spacing: 7) {
            Image(systemName: s.away.wrong(m.reference) ? "exclamationmark.triangle.fill" : "info.circle")
            Text(
                m.page == 1
                    ? lang(
                        "线路来自实际连接，出口 IP 按同线路检测结果推断。",
                        "Routes are observed. IPs are estimates from checks on the same route.")
                    : m.page == 2
                        ? lang(
                            "设置保存在本机，不随分享包发送。",
                            "Preferences stay on this Mac and are excluded from the download.") : info
            ).font(face(d.narrow ? 11 : 12)).lineLimit(d.narrow ? 3 : 2).help(info)
            Spacer(minLength: 0)
            Button {
                m.toggleHide()
            } label: {
                Label(
                    m.hidden ? lang("显示 IP", "Show IP") : lang("隐藏 IP", "Hide IP"),
                    systemImage: m.hidden ? "eye.slash" : "eye"
                ).font(face(12, .semibold)).fixedSize()
            }.buttonStyle(.plain)
        }.foregroundColor(s.away.wrong(m.reference) ? .danger : .soft).padding(.horizontal, d.margin).frame(
            height: d.narrow ? 51 : d.medium ? 37 : 44)
    }
    var emptyView: some View {
        VStack(spacing: 9) {
            Image(systemName: s.connected ? "waveform.path.ecg" : "network").font(face(26)).foregroundColor(
                .ocean)
            Text(
                !s.connected
                    ? lang("未连接到兼容的 Clash Verge", "Clash Verge Rev unavailable")
                    : m.query.isEmpty && m.filter == 0
                        ? lang("等待新的网络活动", "Waiting for activity")
                        : lang("没有符合条件的记录", "No matching connections")
            ).font(face(15, .semibold))
            Text(
                s.needsFixed
                    ? lang(
                        "为避免使用其他出口，检查已暂停。请先恢复原有固定出口配置。",
                        "Checks are paused until the fixed exit profile is active again.")
                    : !s.connected
                        ? lang(
                            "点“刷新全部”可通过系统网络查询公网 IP 和响应时间。启动 Clash Verge 后自动重连。",
                            "Select Refresh All to check IPs and response times. ViaGlance reconnects when Clash Verge Rev starts."
                        )
                        : lang(
                            "打开网站或刷新页面，有数据传输的连接会出现在这里。",
                            "Open or reload a site. Connections will appear as data moves.")
            ).foregroundColor(.soft).font(face(13))
        }.multilineTextAlignment(.center).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    func summary(_ d: LayoutSize) -> some View {
        VStack(spacing: d.gap) {
            HStack(spacing: 8) {
                networkBadge
                Spacer(minLength: 1)
                if d.narrow { Circle().fill(s.connected ? Color.sea : .amber).frame(width: 7, height: 7) }
                if d.width < 980, let t = s.validAt {
                    Text(lang("检测 ", "Checked ") + timeOf(t)).fixedSize().font(face(11)).foregroundColor(
                        .soft)
                }
            }
            CardSet(size: d, cards: cards)
            AdaptiveTraffic(size: d, s: s).help(
                lang(
                    "网速为合计流量，响应时间来自最近的 HTTPS 检测。地区按公网 IP 估算。",
                    "The chart shows total traffic. Times are HTTPS responses. Locations are IP estimates."))
            filters(d)
        }.padding(.top, d.medium ? 8 : 14).padding(.bottom, d.gap)
    }
    @ViewBuilder func dataRows(_ d: LayoutSize) -> some View {
        let entries = m.visible
        let saved = m.watch.saved
        let liveIDs = Set(s.events.compactMap { $0.favorite?.id })
        let keep = Set(saved.map(\.id))
        let waiting = saved.filter { !liveIDs.contains($0.id) && $0.matches(m.query) && m.filter == 0 }
        if entries.isEmpty && waiting.isEmpty {
            emptyView.frame(minHeight: 128)
        } else {
            LazyVStack(spacing: 0) {
                ForEach(saved) { f in
                    let hits = entries.filter { $0.favorite?.id == f.id }
                    if waiting.contains(f) { Inactive(f: f, m: m) }
                    ForEach(hits, id: \.groupKey) { item in VisitRow(dims: d, item: item, m: m) }
                }
                ForEach(entries.filter { !keep.contains($0.favorite?.id ?? "") }, id: \.groupKey) { item in
                    VisitRow(dims: d, item: item, m: m)
                }
            }
        }
    }
    var body: some View {
        GeometryReader { geometry in
            let d = LayoutSize(geometry.size)
            VStack(spacing: 0) {
                titleStrip(d)
                Divider()
                if m.page == 2 {
                    SettingsView(m: m, d: d)
                } else if m.page == 1 {
                    CheckPage(m: m, d: d)
                } else if d.inline || geometry.size.height < 590 {
                    ScrollView(.vertical) {
                        VStack(spacing: 0) {
                            summary(d)
                            if !d.small { ColumnBar(dims: d, showCheck: !m.watch.saved.isEmpty) }
                            dataRows(d)
                        }.frame(maxWidth: .infinity)
                    }.padding(.horizontal, d.margin)
                } else {
                    VStack(spacing: 0) {
                        summary(d)
                        if !d.small {
                            ColumnBar(dims: d, showCheck: !m.watch.saved.isEmpty).clipShape(
                                RoundedRectangle(cornerRadius: 7))
                        }
                        ScrollView(.vertical) { dataRows(d) }.frame(maxHeight: .infinity)
                    }.padding(.horizontal, d.margin)
                }
                Divider()
                footer(d)
            }.frame(width: geometry.size.width, height: geometry.size.height, alignment: .top)
        }.background(Color.white).foregroundColor(.ink)
            .environment(\.locale, Locale(identifier: m.language.isEnglish() ? "en" : "zh-Hans")).id(
                m.language
            ).environment(\.colorScheme, .light).tint(.ocean)

    }
}
