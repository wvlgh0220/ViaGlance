import CoreWLAN
import CryptoKit
import Darwin
import Foundation
import SystemConfiguration

typealias Dict = [String: Any]
let fixedGroup = "中转线路 · 固定 209"
let localSock = "/var/run/clash-verge-service/users/\(getuid())/verge-mihomo.sock"
let checkerHosts = ["myip.ipip.net", "ip.3322.net", "api.ipify.org", "www.cloudflare.com", "ipwho.is"]
let genericHosts = ["api.ipify.org", "www.cloudflare.com"]
func fingerprint(_ ip: String) -> String {
    SHA256.hash(data: Data(ip.utf8)).map { String(format: "%02x", $0) }.joined()
}
func validIP(_ s: String) -> Bool {
    var a = in_addr()
    var b = in6_addr()
    return inet_pton(AF_INET, s, &a) == 1 || inet_pton(AF_INET6, s, &b) == 1
}
func safe(_ str: String) -> String {
    String(
        str.unicodeScalars.filter {
            !CharacterSet.controlCharacters.contains($0) && !(0x202a...0x202e).contains(Int($0.value))
        }.prefix(180))
}
func cleanRelay(_ s: String) -> String {
    var name = s.replacingOccurrences(of: "209 · ", with: "")
    for (key, title) in [
        ("HongKong", "香港 "), ("Hong Kong", "香港 "), ("Tokyo", "东京 "), ("Frankfurt", "法兰克福 "),
        ("California", "加州 "), ("Singapore", "新加坡 "), ("LosAngeles", "洛杉矶 "),
    ] {
        name = name.replacingOccurrences(of: key, with: title)
    }
    if name.contains("://") || name.contains("@") || name.contains("?") { return "自选中转" }
    return safe(name)
}
func readLocal(_ path: String) -> Dict? {
    guard let p = outlet_read(localSock, path) else { return nil }
    defer { free(p) }
    let data = Data(bytes: p, count: strlen(p))
    return (try? JSONSerialization.jsonObject(with: data)) as? Dict
}
enum Route: String, Hashable {
    case direct = "直连"
    case fixed = "固定线路"
    case proxy = "代理"
    case other = "未识别"
    case block = "已拦截"
    case lan = "局域网"
}
func classify(_ chains: [String]) -> Route {
    if chains.isEmpty { return .other }
    if chains.contains(where: { $0.hasPrefix("REJECT") || $0 == "PASS" }) { return .block }
    if chains.first == "DIRECT" { return .direct }
    if chains.contains(fixedGroup) && chains.first?.hasPrefix("209 · ") == true { return .fixed }
    return .proxy
}
struct RawConnection {
    var id: String, host: String, source: String, app: String, path: String, kind: String, network: String,
        ip: String
    var chains: [String], up: Int64, down: Int64
    init?(_ row: Dict) {
        guard let m = row["metadata"] as? Dict, let i = row["id"] as? String else { return nil }
        func str(_ key: String) -> String { m[key] as? String ?? "" }
        id = i
        host = (str("host").isEmpty ? str("sniffHost") : str("host")).lowercased().trimmingCharacters(
            in: CharacterSet(charactersIn: "."))
        source = String(describing: m["sourcePort"] ?? "")
        app = str("process")
        path = str("processPath")
        kind = str("type")
        network = str("network")
        ip = str("destinationIP")
        chains = row["chains"] as? [String] ?? []
        up = (row["upload"] as? NSNumber)?.int64Value ?? 0
        down = (row["download"] as? NSNumber)?.int64Value ?? 0
    }
    var active: Bool { up + down > 0 }
    var basis: String { chains.first ?? "" }
    var route: Route { classify(chains) }
    var isProbe: Bool {
        app.lowercased().contains("viaglance") || path.contains("ViaGlance.app/")
            || app.lowercased().contains("outletmeter")
    }
}
struct Link: Equatable {
    var address = "", device = "", label = "网络未连接", ssid = "", down: Int64 = 0, up: Int64 = 0
    var id: String { "\(device)~\(address)~\(ssid)" }
    static func current() -> Link {
        var chosen = ""
        if let store = SCDynamicStoreCreate(nil, "ViaGlance" as CFString, nil, nil),
            let state = SCDynamicStoreCopyValue(store, "State:/Network/Global/IPv4" as CFString) as? Dict
        {
            chosen = state["PrimaryInterface"] as? String ?? ""
        }
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0 else { return Link() }
        defer { freeifaddrs(list) }
        var ips = [String: String]()
        var bytes = [String: (Int64, Int64)]()
        var cur = list
        while let p = cur {
            cur = p.pointee.ifa_next
            let name = String(cString: p.pointee.ifa_name)
            guard name.hasPrefix("en") || name.hasPrefix("bridge"), let addr = p.pointee.ifa_addr,
                p.pointee.ifa_flags & UInt32(IFF_UP) != 0
            else { continue }
            if addr.pointee.sa_family == AF_INET {
                var buf = [CChar](repeating: 0, count: 96)
                if getnameinfo(
                    addr, socklen_t(addr.pointee.sa_len), &buf, socklen_t(buf.count), nil, 0, NI_NUMERICHOST)
                    == 0
                {
                    let s = String(cString: buf)
                    if !s.hasPrefix("169.254.") { ips[name] = s }
                }
            } else if addr.pointee.sa_family == AF_LINK, let d = p.pointee.ifa_data {
                let x = d.assumingMemoryBound(to: if_data.self).pointee
                bytes[name] = (Int64(x.ifi_obytes), Int64(x.ifi_ibytes))
            }
        }
        guard let dev = ips[chosen] != nil ? chosen : ips.keys.sorted().first, let addr = ips[dev] else {
            return Link()
        }
        var out = Link(address: addr, device: dev, label: "有线或其他网络 · " + dev)
        if let w = CWWiFiClient.shared().interface(), w.interfaceName == dev {
            let ssid = w.ssid() ?? ""
            out.ssid = ssid
            let band = w.wlanChannel()?.channelBand.rawValue ?? 0
            let hz = [1: "2.4 GHz", 2: "5 GHz", 3: "6 GHz"][Int(band)]
            out.label = (ssid.isEmpty ? "Wi-Fi" : safe(ssid)) + (hz.map { " · " + $0 } ?? "")
        }
        out.up = bytes[dev]?.0 ?? 0
        out.down = bytes[dev]?.1 ?? 0
        return out
    }
}
struct Setup {
    var port = 0, mode = "", relay = "", group = "", tun = false
    var selection = "", firstChoice = ""
    var available: Bool { port > 0 }
    var isFixed: Bool { group == fixedGroup && mode == "rule" && relay.hasPrefix("209 · ") }
    var id: String { "\(port)|\(mode)|\(group)|\(relay)|\(tun)" }
    static func current() -> Setup {
        guard let cfg = readLocal("/configs"), let port = cfg["mixed-port"] as? Int, port > 0, port < 65536
        else { return Setup() }
        let proxies = readLocal("/proxies")?["proxies"] as? [String: Dict] ?? [:]
        let mode = cfg["mode"] as? String ?? ""
        let group = mode == "rule" && proxies[fixedGroup] != nil ? fixedGroup : "GLOBAL"
        var name = group
        for _ in 0..<10 {
            guard let next = proxies[name]?["now"] as? String, !next.isEmpty, next != name else { break }
            name = next
        }
        let first = proxies[group]?["now"] as? String ?? ""
        let type = (proxies[first]?["type"] as? String ?? "").lowercased()
        let selected: String
        if mode == "direct" {
            selected = "全局直连"
        } else if first.contains("自动选优") || type == "urltest" {
            selected = "自动选优"
        } else if first.contains("故障切换") || type == "fallback" {
            selected = "故障切换"
        } else if type == "loadbalance" {
            selected = "负载均衡"
        } else {
            selected = mode == "global" ? "全局模式" : "手动选择"
        }
        return Setup(
            port: port, mode: mode, relay: name, group: group,
            tun: (cfg["tun"] as? Dict)?["enable"] as? Bool ?? false, selection: selected, firstChoice: first)
    }
}
func rows(_ obj: Dict) -> [RawConnection] {
    (obj["connections"] as? [Dict] ?? []).compactMap(RawConnection.init)
}
final class RequestCheck {
    var host: String, setup: Setup, found: RawConnection?
    init(_ name: String, _ settings: Setup) {
        host = name
        setup = settings
    }
    func match(_ port: Int32) -> Bool {
        guard port > 0 else { return false }
        for _ in 0..<4 {
            if let raw = readLocal("/connections"),
                let item = rows(raw).first(where: { $0.host == host && $0.source == String(port) })
            {
                found = item
                if setup.isFixed {
                    return checkerHosts.prefix(2).contains(host)
                        ? item.route == .direct : item.route == .fixed && item.basis == setup.relay
                }
                return item.route == .direct || item.route == .proxy || item.route == .fixed
            }
            usleep(30000)
        }
        return false
    }
}
func validate(_ ptr: UnsafeMutableRawPointer?, _ port: Int32) -> Int32 {
    guard let p = ptr else { return 0 }
    return Unmanaged<RequestCheck>.fromOpaque(p).takeUnretainedValue().match(port) ? 1 : 0
}
func extractIP(_ body: String, _ host: String) -> String? {
    let text = body.trimmingCharacters(in: .whitespacesAndNewlines)
    var s = text
    if host == "www.cloudflare.com" {
        s =
            text.components(separatedBy: "\n").first(where: { $0.hasPrefix("ip=") }).map {
                String($0.dropFirst(3))
            } ?? ""
    } else if host == "myip.ipip.net" {
        s =
            text.range(of: #"\b(?:\d{1,3}\.){3}\d{1,3}\b"#, options: .regularExpression).map {
                String(text[$0])
            } ?? ""
    }
    return validIP(s) ? s : nil
}
struct Reading {
    let site: String, ip: String?, route: Route, basis: String, ms: Int, cn: Bool
    var place: String = ""
}
let sites = [
    "https://myip.ipip.net/", "https://ip.3322.net/", "https://api.ipify.org/",
    "https://www.cloudflare.com/cdn-cgi/trace",
    "https://ipwho.is/?lang=zh-CN&fields=success,ip,country_code,country,region,city",
]
func probe(_ index: Int, _ cfg: Setup) -> Reading {
    let host = checkerHosts[index]
    let english = AppLanguage.saved(in: .standard).isEnglish()
    let url = english ? sites[index].replacingOccurrences(of: "lang=zh-CN", with: "lang=en") : sites[index]
    let start = ProcessInfo.processInfo.systemUptime
    let check = RequestCheck(host, cfg)
    var text = ""
    if cfg.available {
        if let p = outlet_probe(Int32(cfg.port), url, validate, Unmanaged.passUnretained(check).toOpaque()) {
            text = String(cString: p)
            free(p)
        }
    } else {
        text = systemRequest(url)
    }
    let ms = Int((ProcessInfo.processInfo.systemUptime - start) * 1000)
    let location = locationResult(text, host)
    return Reading(
        site: host, ip: location.0, route: check.found?.route ?? .other, basis: check.found?.basis ?? "",
        ms: ms, cn: text.contains("中国"), place: location.1)
}
private final class DataBox: @unchecked Sendable { var text = "" }
func systemRequest(_ url: String) -> String {
    let s = URLSessionConfiguration.ephemeral
    s.timeoutIntervalForRequest = 8
    s.timeoutIntervalForResource = 10
    s.httpShouldSetCookies = false
    s.urlCredentialStorage = nil
    s.urlCache = nil
    let session = URLSession(configuration: s)
    let sem = DispatchSemaphore(value: 0)
    let box = DataBox()
    session.dataTask(with: URL(string: url)!) { data, response, _ in
        if let d = data, d.count < 16384, let r = response as? HTTPURLResponse, r.statusCode == 200,
            r.url?.host == URL(string: url)?.host
        {
            box.text = String(decoding: d, as: UTF8.self)
        }
        sem.signal()
    }.resume()
    let ok = sem.wait(timeout: .now() + 11) == .success
    session.invalidateAndCancel()
    return ok ? box.text : ""
}
func locationResult(_ text: String, _ host: String) -> (String?, String) {
    if host == "ipwho.is" {
        guard let obj = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? Dict,
            obj["success"] as? Bool == true, let ip = obj["ip"] as? String, validIP(ip)
        else { return (nil, "") }
        var parts = [String]()
        for k in ["country", "region", "city"] {
            var s = obj[k] as? String ?? ""
            s = safe(s).trimmingCharacters(in: .whitespacesAndNewlines)
            if k == "country", obj["country_code"] as? String == "US" { s = "美国" }
            if !s.isEmpty && s.count < 42 && !parts.contains(s) && !validIP(s) { parts.append(s) }
        }
        return (ip, parts.joined(separator: " · "))
    }
    let ip = extractIP(text, host)
    if host == "myip.ipip.net", let pos = text.range(of: "来自于"), ip != nil {
        let suffix = String(text[pos.upperBound...])
        let bits = suffix.components(
            separatedBy: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "：:"))
        ).filter { !$0.isEmpty }
        var names = [String]()
        for b in bits.prefix(3) {
            let part = safe(b)
            if ["电信", "移动", "联通", "广电", "教育网", "网通", "铁通", "阿里云"].contains(where: { part.contains($0) }) {
                break
            }
            if !part.isEmpty && part.count < 28 && !names.contains(part) && !validIP(part) {
                names.append(part)
            }
        }
        return (ip, names.joined(separator: " · "))
    }
    if host == "www.cloudflare.com",
        let line = text.components(separatedBy: "\n").first(where: { $0.hasPrefix("loc=") })
    {
        let iso = String(line.dropFirst(4)).trimmingCharacters(in: .whitespacesAndNewlines)
        return (ip, Locale(identifier: "zh_Hans").localizedString(forRegionCode: iso) ?? "")
    }
    return (ip, "")
}
func combineGeo(_ data: [Reading], _ extra: Reading?) -> [Reading] {
    let sites = data.filter { genericHosts.contains($0.site) }
    guard let geo = extra, let ip = geo.ip, !geo.place.isEmpty, sites.count == 2,
        sites.allSatisfy({ $0.ip == ip && $0.route == geo.route && $0.basis == geo.basis })
    else { return data }
    return data.map {
        var r = $0
        if r.site == "www.cloudflare.com" { r.place = geo.place }
        return r
    }
}
func scan(_ config: Setup, withLocation: Bool = true) -> [Reading] {
    var data = [Reading]()
    let lock = NSLock()
    DispatchQueue.concurrentPerform(iterations: withLocation ? 5 : 4) { idx in
        let x = probe(idx, config)
        lock.lock()
        data.append(x)
        lock.unlock()
    }
    let checked = data.filter { $0.site != "ipwho.is" }
    return combineGeo(checked, data.first { $0.site == "ipwho.is" })
}
struct Verdict {
    let list: [Reading]
    var ips: Set<String> { Set(list.compactMap { $0.ip }) }
    var unique: String? { ips.count == 1 ? ips.first : nil }
    var complete: Bool { list.count == 2 && list.allSatisfy { $0.ip != nil } && unique != nil }
    var location: String {
        guard complete else { return "" }
        return list.first { !$0.place.isEmpty }?.place ?? ""
    }
    var china: Bool { list.contains { $0.cn && $0.ip != nil } }
    var ms: Int? { list.compactMap { $0.ip != nil ? $0.ms : nil }.min() }
    var conflict: Bool { ips.count > 1 }
    func wrong(_ reference: String) -> Bool {
        !reference.isEmpty && ips.contains { fingerprint($0) != reference }
    }
    func matched(_ reference: String) -> Bool { !reference.isEmpty && complete && !wrong(reference) }
    var route: Route { Set(list.map(\.route)).count == 1 ? list.first?.route ?? .other : .other }
    func covers(_ role: Route, _ basis: String) -> Bool {
        complete && route == role
            && (role == .direct
                || ([Route.proxy, .fixed].contains(role) && !basis.isEmpty
                    && list.allSatisfy { $0.basis == basis }))
    }
}

struct Target: Identifiable, Hashable {
    let title: String, host: String
    var domestic: Bool = false
    var id: String { host }
    var favorite: Favorite? { Favorite.fromHost(host) }
    static let list: [Target] = [
        Target(title: "OpenAI", host: "openai.com"), Target(title: "ChatGPT", host: "chatgpt.com"),
        Target(title: "谷歌 Gemini", host: "gemini.google.com"),
        Target(title: "抖音", host: "www.douyin.com", domestic: true),
        Target(title: "小红书", host: "www.xiaohongshu.com", domestic: true),
        Target(title: "Claude", host: "claude.ai"),
        Target(title: "Muse", host: "muse.ai"), Target(title: "谷歌", host: "www.google.com"),
        Target(title: "微信", host: "weixin.qq.com", domestic: true),
        Target(title: "豆包", host: "www.doubao.com", domestic: true),
        Target(title: "百度", host: "www.baidu.com", domestic: true),
        Target(title: "哔哩哔哩", host: "www.bilibili.com", domestic: true),
    ]
    static let supported: [Target] = {
        var all = list
        for f in Favorite.catalog where !all.contains(where: { $0.favorite == f }) {
            let h = f.host
            let home = ["深度求索", "剪映", "淘宝", "京东", "微博", "知乎", "腾讯", "飞书", "腾讯会议", "钉钉", "支付宝"].contains(
                f.display)
            if !h.isEmpty { all.append(Target(title: f.display, host: h, domestic: home)) }
        }
        return all
    }()
}
struct RouteResult {
    let route: Route, basis: String, ip: String?, status: String, severity: Int
    static func failed(_ text: String) -> RouteResult {
        RouteResult(route: .other, basis: "", ip: nil, status: text, severity: 1)
    }
    static func interpret(
        _ target: Target, _ observed: RawConnection?, _ baseline: [Reading], _ cfg: Setup, _ reference: String
    ) -> RouteResult {
        guard let c = observed, c.host == target.host else { return .failed("未捕捉到") }
        var detected: String?
        for pair in [true, false] {
            let d = Verdict(list: baseline.filter { checkerHosts.prefix(2).contains($0.site) == pair })
            if d.covers(c.route, c.basis) {
                detected = d.unique
                break
            }
        }
        func result(_ text: String, _ level: Int) -> RouteResult {
            RouteResult(route: c.route, basis: c.basis, ip: detected, status: text, severity: level)
        }
        if c.route == .block { return result("已拦截", 1) }
        if cfg.isFixed {
            if target.domestic && c.route != .direct { return result("未走直连", 2) }
            if !target.domestic && (c.route != .fixed || c.basis != cfg.relay) { return result("线路异常", 2) }
        }
        guard let ip = detected else { return result("出口待确认", 1) }
        if !target.domestic && !reference.isEmpty {
            return fingerprint(ip) == reference ? result("地址匹配", 0) : result("地址不同", 2)
        }
        return c.route == .direct ? result("已直连", 0) : result("线路已核对", 0)
    }
}
func handshake(_ target: Target, _ config: Setup) -> RawConnection? {
    guard Target.supported.contains(target), config.available else { return nil }
    let check = RequestCheck(target.host, config)
    // Only let TLS establish. Return false from libcurl's prereq callback before any HTTP request.
    let p = outlet_probe(
        Int32(config.port), "https://" + target.host + "/",
        { ptr, port in
            guard let p = ptr else { return 0 }
            let test = Unmanaged<RequestCheck>.fromOpaque(p).takeUnretainedValue()
            _ = test.match(port)
            return 0
        }, Unmanaged.passUnretained(check).toOpaque())
    if let p = p { free(p) }
    return check.found
}
struct Report {
    var id: String, started: Date, readings: [Reading], results: [String: RouteResult]
    var dates = [String: Date]()
    func date(_ key: String) -> Date? { results[key] == nil ? nil : dates[key] ?? started }
    func merged(with old: Report?) -> Report {
        var copy = self
        copy.dates = Dictionary(uniqueKeysWithValues: results.keys.map { ($0, started) })
        guard let old = old, old.id == id else { return copy }
        for (key, value) in old.results where copy.results[key] == nil {
            copy.results[key] = value
            copy.dates[key] = old.date(key)
        }
        let seen = Set(readings.map(\.site))
        copy.readings += old.readings.filter { !seen.contains($0.site) }
        return copy
    }
}
func selfCheck(targets: [Target], expected: Snapshot, reference: String) -> Report? {
    guard expected.connected, !expected.needsFixed, expected.config.available, !targets.isEmpty else {
        return nil
    }
    let cfg = expected.config
    let link = expected.link
    func valid() -> Bool { Setup.current().id == cfg.id && Link.current().id == link.id }
    guard valid() else { return nil }
    let now = Date()
    let data: [Reading]
    if cfg.isFixed, targets.count == 1, let target = targets.first {
        let first = target.domestic ? 0 : 2
        let pairLock = NSLock()
        var pair = [Reading]()
        DispatchQueue.concurrentPerform(iterations: 2) { idx in
            let value = probe(idx + first, cfg)
            pairLock.lock()
            pair.append(value)
            pairLock.unlock()
        }
        data = pair
    } else {
        data = scan(cfg, withLocation: false)
    }
    let away = Verdict(list: data.filter { genericHosts.contains($0.site) })
    let skipForeign =
        !reference.isEmpty && (!away.matched(reference) || (cfg.isFixed && !away.covers(.fixed, cfg.relay)))
    var results = [String: RouteResult]()
    let mutex = NSLock()
    for start in stride(from: 0, to: targets.count, by: 4) {
        guard valid() else { return nil }
        let batch = Array(targets[start..<min(start + 4, targets.count)])
        DispatchQueue.concurrentPerform(iterations: batch.count) { i in
            let t = batch[i]
            let result: RouteResult
            if skipForeign && !t.domestic {
                result = RouteResult(
                    route: .other, basis: "", ip: nil, status: away.wrong(reference) ? "出口异常，跳过" : "出口未核实",
                    severity: away.wrong(reference) ? 2 : 1)
            } else {
                result = RouteResult.interpret(t, handshake(t, cfg), data, cfg, reference)
            }
            mutex.lock()
            results[t.id] = result
            mutex.unlock()
        }
    }
    guard valid() else { return nil }
    return Report(id: expected.id, started: now, readings: data, results: results)
}
