import Foundation

let siteTable: [(String, [String])] = [
    ("小红书", ["xiaohongshu.com", "xhscdn.com", "xhslink.com", "xiaohongshu.cn"]),
    (
        "抖音",
        [
            "douyin.com", "douyincdn.com", "douyinpic.com", "douyinstatic.com", "douyinvod.com",
            "iesdouyin.com", "douyinliving.com",
        ]
    ),
    ("ChatGPT", ["chatgpt.com", "chat.openai.com", "oaistatic.com", "oaiusercontent.com"]),
    ("OpenAI", ["openai.com"]),
    (
        "谷歌 Gemini",
        ["gemini.google.com", "gemini.google", "aistudio.google.com", "generativelanguage.googleapis.com"]
    ),
    ("谷歌邮箱", ["mail.google.com", "gmail.com"]), ("谷歌云端硬盘", ["drive.google.com"]),
    ("谷歌文档", ["docs.google.com"]),
    (
        "谷歌",
        [
            "google.com", "google.cn", "gstatic.com", "googleapis.com", "googleusercontent.com",
            "googlevideo.com",
        ]
    ),
    ("YouTube", ["youtube.com", "youtu.be", "ytimg.com"]),
    ("微信", ["weixin.qq.com", "wechat.com", "weixin.com", "wx.qq.com", "qpic.cn", "wxapp.tc.qq.com"]),
    ("腾讯", ["qq.com", "tencent.com", "gtimg.com"]), ("Muse", ["muse.ai"]),
    ("Claude", ["claude.ai", "claude.com", "anthropic.com"]),
    ("豆包", ["doubao.com", "doubao.cn"]), ("深度求索", ["deepseek.com"]), ("剪映", ["jianying.com"]),
    ("淘宝", ["taobao.com", "alicdn.com", "tmall.com"]), ("京东", ["jd.com", "360buyimg.com"]),
    ("百度", ["baidu.com", "bdstatic.com"]),
    ("哔哩哔哩", ["bilibili.com", "biliapi.net", "hdslb.com", "bilivideo.com"]),
    ("微博", ["weibo.com", "weibo.cn", "sinaimg.cn"]), ("知乎", ["zhihu.com", "zhimg.com"]),
    ("微软", ["microsoft.com", "live.com", "office.com"]),
    ("苹果", ["apple.com", "icloud.com", "apple-dns.net", "icloud-content.com"]),
    ("GitHub", ["github.com", "githubusercontent.com"]),
    ("Instagram", ["instagram.com", "cdninstagram.com"]), ("Facebook", ["facebook.com", "fbcdn.net"]),
    ("飞书", ["feishu.cn", "feishucdn.com"]),
    ("腾讯会议", ["meeting.tencent.com"]), ("钉钉", ["dingtalk.com"]),
    ("支付宝", ["alipay.com", "alipayobjects.com"]),
]
let serviceByDomain: [String: String] = Dictionary(
    siteTable.flatMap { title, names in names.map { ($0, title) } }, uniquingKeysWith: { a, _ in a })
func titleFor(_ host: String) -> String? {
    var h = host[...]
    while !h.isEmpty {
        if let n = serviceByDomain[String(h)] { return n }
        guard let i = h.firstIndex(of: ".") else { break }
        h = h[h.index(after: i)...]
    }
    return nil
}
func appName(_ process: String, _ path: String) -> String {
    let v = process.lowercased()
    for (word, display) in [
        ("google chrome", "Chrome"), ("chatgpt", "ChatGPT"), ("gemini", "Gemini"), ("wechat", "微信"),
        ("weixin", "微信"), ("safari", "Safari"), ("codex", "Codex"), ("firefox", "Firefox"),
        ("msedge", "Edge"), ("microsoft edge", "Edge"), ("brave browser", "Brave"), ("claude", "Claude"),
    ] {
        if v.contains(word) { return display }
    }
    if let parent = path.components(separatedBy: "/").first(where: { $0.hasSuffix(".app") }) {
        return safe(String(parent.dropLast(4)))
    }
    return process.isEmpty ? "未知应用" : safe(process.components(separatedBy: " (").first ?? process)
}
func appPath(_ str: String) -> String {
    guard
        str.hasPrefix("/Applications/") || str.hasPrefix("/System/Applications/")
            || str.hasPrefix(NSHomeDirectory() + "/Applications/"), let end = str.range(of: ".app/")
    else { return "" }
    return String(str[..<end.lowerBound]) + ".app"
}
func isLAN(_ host: String) -> Bool {
    if host == "localhost" || host.hasSuffix(".local") || host == "::1" { return true }
    guard validIP(host) else { return false }
    if host.contains(":") { return host.hasPrefix("fe80:") || host.hasPrefix("fc") || host.hasPrefix("fd") }
    if host.hasPrefix("10.") || host.hasPrefix("192.168.") || host.hasPrefix("127.")
        || host.hasPrefix("169.254.")
    {
        return true
    }
    let p = host.split(separator: ".")
    return p.count == 4 && p[0] == "172" && (16...31).contains(Int(p[1]) ?? 0)
}
struct VisitKey: Hashable {
    let app: String, host: String, route: Route, via: String
}
struct Visit: Identifiable {
    let id: VisitKey, appPath: String, name: String
    var touched: Date, down: Int64, up: Int64, initial: Bool
    var domains = [String]()
    var route: Route { id.route }
    var app: String { id.app }
    var host: String { id.host }
    func matches(_ query: String) -> Bool {
        query.isEmpty
            || [
                app, host, name, route.rawValue, englishName(name), englishName(app),
                englishName(route.rawValue),
            ].contains { $0.localizedCaseInsensitiveContains(query) }
    }
}
struct Sample: Equatable {
    let time: Date
    var down: Double, up: Double
}
struct Tracker {
    var retention: Double = 180
    var visits = [VisitKey: Visit](), previous = [String: (Int64, Int64)]()
    var last: Date?, totalUp: Int64 = 0, totalDown: Int64 = 0
    var points = [Sample](), first = true
    mutating func add(_ list: [RawConnection], down: Int64, up: Int64, now: Date) {
        if let last = last {
            let elapsed = now.timeIntervalSince(last)
            if elapsed > 0.15 && elapsed < 6 {
                points.append(
                    Sample(
                        time: now, down: Double(max(0, down - totalDown)) / elapsed,
                        up: Double(max(0, up - totalUp)) / elapsed))
            } else if elapsed >= 6 {
                points.removeAll()
            }
        }
        self.last = now
        totalDown = down
        totalUp = up
        points.removeAll { now.timeIntervalSince($0.time) > 60 }
        var counters = [String: (Int64, Int64)]()
        for row in list where row.active && row.kind.lowercased() != "inner" && !row.isProbe {
            let d = row.down
            let u = row.up
            counters[row.id] = (d, u)
            let before = previous[row.id] ?? (0, 0)
            guard d > before.0 || u > before.1 else { continue }
            let h = safe(row.host.isEmpty ? row.ip : row.host)
            guard !h.isEmpty, !h.contains("/"), !h.contains("@"), !h.contains("?"), !h.contains("#") else {
                continue
            }
            let app = appName(row.app, row.path)
            let r = (row.route == .direct && (isLAN(h) || isLAN(row.ip))) ? Route.lan : row.route
            let key = VisitKey(app: app, host: h, route: r, via: row.basis)
            let label = titleFor(h) ?? (validIP(h) ? "IP 连接" : h)
            var item =
                visits[key]
                ?? Visit(
                    id: key, appPath: appPath(row.path), name: label, touched: now, down: 0, up: 0,
                    initial: first)
            item.touched = now
            item.initial = first
            item.down += max(0, d - before.0)
            item.up += max(0, u - before.1)
            visits[key] = item
        }
        first = false
        previous = counters
        visits = visits.filter { now.timeIntervalSince($0.value.touched) <= retention }
        if visits.count > 400 {
            let keep = visits.values.sorted { $0.touched > $1.touched }.prefix(320)
            visits = Dictionary(uniqueKeysWithValues: keep.map { ($0.id, $0) })
        }
    }
    var recent: [Visit] {
        visits.values.sorted { a, b in
            if a.touched != b.touched { return a.touched > b.touched }
            if (a.host == a.name) != (b.host == b.name) { return b.host == b.name }
            if (a.host.hasPrefix("www.")) != (b.host.hasPrefix("www.")) { return a.host.hasPrefix("www.") }
            return a.down + a.up > b.down + b.up
        }
    }
}
func volume(_ bytes: Double, _ rate: Bool = false) -> String {
    let value = max(bytes, 0)
    var result = ""
    for (cutoff, unit) in [(1e9, "GB"), (1e6, "MB"), (1e3, "KB"), (1.0, "B")] {
        if value >= cutoff || cutoff == 1 {
            let x = value / cutoff
            result = String(format: (x >= 100 || cutoff == 1) ? "%.0f" : "%.2f", x) + " " + unit
            break
        }
    }
    return result + (rate ? "/s" : "")
}
extension Visit {
    var groupKey: VisitKey {
        guard titleFor(host) != nil else { return id }
        return VisitKey(app: app, host: "@" + name, route: route, via: id.via)
    }
    static func grouped(_ entries: [Visit]) -> [Visit] {
        var order = [VisitKey]()
        var groups = [VisitKey: Visit]()
        for item in entries {
            let key = item.groupKey
            if var prev = groups[key] {
                prev.domains.append(item.host)
                prev.down += item.down
                prev.up += item.up
                groups[key] = prev
            } else {
                order.append(key)
                groups[key] = item
            }
        }
        return order.compactMap { groups[$0] }
    }
}

struct Favorite: Identifiable, Hashable {
    let id: String
    let display: String
    var domains: [String]
    var host: String { domains.first ?? "" }
    static let catalog: [Favorite] = siteTable.map { Favorite(id: "s:" + $0.0, display: $0.0, domains: $0.1) }
    static let mapped = Dictionary(uniqueKeysWithValues: catalog.map { ($0.display, $0) })
    static func fromHost(_ host: String) -> Favorite? {
        let h = host.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !validIP(h), h.count <= 180, h.contains("."), !h.hasSuffix(".local"),
            h.range(
                of: #"^[a-z0-9](?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]*[a-z0-9])?)+$"#,
                options: .regularExpression) != nil
        else { return nil }
        if let n = titleFor(h) { return mapped[n] }
        return Favorite(id: "d:" + h, display: h, domains: [h])
    }
    static func restore(_ key: String) -> Favorite? {
        if key.hasPrefix("s:") { return mapped[String(key.dropFirst(2))] }
        if key.hasPrefix("d:") { return fromHost(String(key.dropFirst(2))) }
        return nil
    }
    func matches(_ q: String) -> Bool {
        q.isEmpty || display.localizedCaseInsensitiveContains(q)
            || englishName(display).localizedCaseInsensitiveContains(q)
            || domains.contains { $0.localizedCaseInsensitiveContains(q) }
    }
}
extension Visit {
    var favorite: Favorite? { Favorite.mapped[name] ?? Favorite.fromHost(host) }
}
struct WatchList {
    private(set) var saved: [Favorite] = []
    init(_ keys: [String]) {
        var ids = Set<String>()
        saved = keys.compactMap(Favorite.restore).filter { ids.insert($0.id).inserted }
    }
    mutating func toggle(_ value: Favorite) {
        if let i = saved.firstIndex(of: value) { saved.remove(at: i) } else { saved.append(value) }
    }
    mutating func shift(_ value: Favorite, _ offset: Int) {
        guard let i = saved.firstIndex(of: value), saved.indices.contains(i + offset) else { return }
        saved.swapAt(i, i + offset)
    }
    func ranked(_ rows: [Visit], only: Bool) -> [Visit] {
        guard !saved.isEmpty else { return only ? [] : rows }
        var sections = [String: [Visit]]()
        var rest = [Visit]()
        let ids = Set(saved.map(\.id))
        for row in rows {
            if let k = row.favorite?.id, ids.contains(k) {
                sections[k, default: []].append(row)
            } else if !only {
                rest.append(row)
            }
        }
        return saved.flatMap { sections[$0.id] ?? [] } + rest
    }
}
