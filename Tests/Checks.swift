import AppKit
import SwiftUI

var passed = 0
func check(_ condition: Bool, _ message: String) {
    guard condition else { fatalError("FAILED " + message) }
    passed += 1
}
func row(
    _ name: String, _ r: [String], _ size: Int64, _ id: String, _ proc: String = "Google Chrome Helper",
    _ type: String = "HTTPS"
) -> RawConnection {
    let meta: Dict = ["process": proc, "type": type, "host": name]
    return RawConnection([
        "id": id, "metadata": meta, "download": NSNumber(value: size), "upload": 0, "chains": r,
    ])!
}
@main struct Tests {
    static func main() {
        let route = ["209 · Tokyo2", "自动", fixedGroup]
        let direct = ["DIRECT"]
        check(titleFor("www.xiaohongshu.com") == "小红书", "XHS")
        check(titleFor("gemini.google.com") == "谷歌 Gemini", "Gemini")
        check(titleFor("chatgpt.com.fake.test") == nil, "suffix")
        check(titleFor("notdouyin.com") == nil, "boundary")
        check(isLAN("192.168.10.2") && !isLAN("203.0.113.20"), "local network")
        check(classify(route) == .fixed && classify(["209 · Tokyo2"]) != .fixed, "fixed")
        check(classify(["DIRECT"]) == .direct && classify([]) == .other, "direct")
        check(classify(["REJECT"]) == .block, "blocked")
        check(extractIP("<html>403</html>", "api.ipify.org") == nil, "invalid body")
        check(extractIP("ip=203.0.113.19\nloc=US\n", "www.cloudflare.com") == "203.0.113.19", "trace")
        var t = Tracker()
        let now = Date()
        let entries = [
            row("chatgpt.com", route, 250, "a"), row("www.douyin.com", direct, 180, "b"),
            row("ignored.com", [], 1, "c", "", "Inner"), row("api.ipify.org", route, 500, "d", "OutletMeter"),
            row("none.org", direct, 0, "e"),
        ]
        t.add(entries, down: 1000, up: 50, now: now)
        check(t.recent.count == 2 && t.recent.allSatisfy { $0.initial }, "initial and filtered")
        t.add(entries, down: 1450, up: 90, now: now.addingTimeInterval(1))
        check(t.samplesForTest && t.recent.count == 2, "counter")
        t.add([row("chatgpt.com", route, 260, "a")], down: 10, up: 0, now: now.addingTimeInterval(2))
        check(
            t.recent.first?.down == 260 && t.points.last?.down == 0 && t.recent.first?.initial == false,
            "reuse and reset")
        check(t.recent.first!.matches("chrome") && t.recent.first!.matches("ChatGPT"), "search")
        t.add([], down: 0, up: 0, now: now.addingTimeInterval(185))
        check(t.recent.isEmpty && t.points.isEmpty, "expire")
        let a = "203.0.113.9"
        let b = "203.0.113.10"
        let ref = fingerprint(a)
        func r(_ ip: String?, _ via: String = "a") -> Reading {
            Reading(site: "api.ipify.org", ip: ip, route: .proxy, basis: via, ms: 1, cn: false)
        }
        let yes = Verdict(list: [r(a), r(a)])
        check(yes.matched(ref) && !yes.matched("") && !yes.wrong(""), "target match")
        check(!Verdict(list: [r(a), r(nil)]).matched(ref), "timeout")
        check(Verdict(list: [r(a), r(b)]).wrong(ref), "wrong IP")
        check(!Verdict(list: [r(a), r(b)]).complete, "disagree")
        check(yes.covers(.proxy, "a") && !yes.covers(.direct, "a") && !yes.covers(.proxy, "b"), "association")
        check(!Verdict(list: [r(a), r(a, "b")]).covers(.proxy, "a"), "mixed")
        let m = Meter(start: false)
        m.reference = ""
        m.hidden = false
        var s = Snapshot()
        s.connected = true
        s.data = [r(a), r(a)]
        let v = Visit(
            id: VisitKey(app: "Chrome", host: "chatgpt.com", route: .proxy, via: "a"), appPath: "",
            name: "ChatGPT", touched: now, down: 1, up: 1, initial: false)
        s.events = [v]
        m.snapshot = s
        check(s.address(for: v) == a, "display")
        m.filter = 1
        check(m.visible.isEmpty, "filter")
        m.filter = 2
        check(m.visible.count == 1, "proxy")
        m.query = "小红书"
        check(m.visible.isEmpty, "search miss")
        s.connected = false
        check(s.address(for: v) == nil, "disconnected")
        check(!m.snapshot.fixed, "other config")
        let w = Visit(
            id: VisitKey(app: "Chrome", host: "www.chatgpt.com", route: .proxy, via: "a"), appPath: "",
            name: "ChatGPT", touched: now, down: 3, up: 1, initial: false)
        let y = Visit(
            id: VisitKey(app: "Chrome", host: "chatgpt.com", route: .direct, via: "DIRECT"), appPath: "",
            name: "ChatGPT", touched: now, down: 3, up: 1, initial: false)
        let merged = Visit.grouped([v, w, y])
        check(
            merged.count == 2 && merged.first?.domains.count == 1 && merged.first?.down == 4,
            "domain merge and route separation")
        check(merged.last?.route == .direct, "do not merge across exits")
        m.toggleHide()
        check(m.hidden && m.query.isEmpty, "hide")
        m.toggleHide()
        check(!m.hidden, "show")
        let local = locationResult("当前 IP：203.0.113.9  来自于：中国 湖南 长沙  电信", "myip.ipip.net")
        check(local.0 == a && local.1 == "中国 · 湖南 · 长沙", "local place")
        let details = locationResult(
            #"{"ip":"203.0.113.9","country_code":"US","region":"加利福尼亚州","city":"示例市","success":true}"#,
            "ipwho.is")
        check(details.0 == a && details.1.hasPrefix("美国"), "geo")
        var geo = r(a)
        geo.place = "示例"
        var cf = r(a)
        cf = Reading(site: "www.cloudflare.com", ip: a, route: .proxy, basis: "a", ms: 3, cn: false)
        check(combineGeo([r(a), cf], geo).last?.place == "示例", "place match")
        var other = r(b)
        other.place = "错误地点"
        check(combineGeo([r(a), cf], other).last?.place == "", "do not assign different address")
        other = r(a, "b")
        other.place = "错误地点"
        check(combineGeo([r(a), cf], other).last?.place == "", "do not mix routes")
        check(cleanRelay("209 · Tokyo2") == "东京 2", "Tokyo")
        check(cleanRelay("209 · HongKong3") == "香港 3", "Hong Kong")
        let savedSuite = "local.outlet.preview." + UUID().uuidString
        let box = UserDefaults(suiteName: savedSuite)!
        defer { box.removePersistentDomain(forName: savedSuite) }
        let tmp = Meter(start: false, defaults: box)
        tmp.snapshot = s
        tmp.snapshot.events = [w, y]
        let chat = Favorite.fromHost("chatgpt.com")!
        let douyin = Favorite.fromHost("www.douyin.com")!
        check(chat == Favorite.fromHost("cdn.oaistatic.com"), "canonical aliases")
        check(Favorite.fromHost("test.com/bad") == nil && Favorite.fromHost(a) == nil, "no paths or IP saved")
        check(Favorite.fromHost("foo.example.com")?.id == "d:foo.example.com", "unknown host")
        check(tmp.watch.saved.isEmpty, "start empty")
        tmp.star(chat)
        tmp.star(douyin)
        tmp.move(douyin, -1)
        check(tmp.watch.saved == [douyin, chat], "priority")
        check(Meter(start: false, defaults: box).watch.saved == [douyin, chat], "local persistence")
        let dyVisit = Visit(
            id: VisitKey(app: "Chrome", host: "www.douyin.com", route: .direct, via: "DIRECT"), appPath: "",
            name: "抖音", touched: now, down: 10, up: 1, initial: false)
        tmp.snapshot.events.append(dyVisit)
        check(tmp.visible.first?.name == "抖音" && tmp.visible.count == 3, "pin sorting and route split")
        tmp.chooseSaved()
        check(tmp.selected == Set(["www.douyin.com", "chatgpt.com"]), "preflight from pins")
        tmp.star(chat)
        check(tmp.watch.saved == [douyin], "remove")
        tmp.hidden = true
        tmp.masking(true)
        check(tmp.masked("203.0.113.35") == "203.•••.•••.35", "partial")
        check(!tmp.masked("2001:db8::1").contains("2001"), "IPv6 masking")
        tmp.masking(false)
        check(!tmp.masked(a).contains("203"), "complete mask")
        tmp.hidden = false
        check(tmp.masked(a) == a, "show")
        let cfg = Setup(port: 1234, mode: "rule", relay: route[0], group: fixedGroup, tun: true)
        let tests = Target.list
        let obs = row("chatgpt.com", route, 10, "r")
        let baseline = genericHosts.map {
            Reading(site: $0, ip: a, route: .fixed, basis: route[0], ms: 1, cn: false)
        }
        check(RouteResult.interpret(tests[1], obs, baseline, cfg, ref).severity == 0, "preflight healthy")
        check(
            RouteResult.interpret(tests[1], obs, baseline, cfg, fingerprint(b)).severity == 2,
            "preflight changed")
        check(
            RouteResult.interpret(tests[1], obs, [], cfg, ref).ip == nil,
            "no inference without matching sample")
        check(RouteResult.interpret(tests[1], nil, baseline, cfg, ref).severity == 1, "no connection")
        check(
            RouteResult.interpret(tests[1], row("chatgpt.com", direct, 1, "d"), baseline, cfg, ref).severity
                == 2, "unexpected path")
        check(
            RouteResult.interpret(tests[1], row("gemini.google.com", route, 1, "c"), baseline, cfg, ref).ip
                == nil, "unrelated")
        check(Set(Target.supported.map(\.id)).count == Target.supported.count, "no duplicate checks")
        check(
            Target.supported.allSatisfy { !$0.host.contains("/") && !validIP($0.host) },
            "curated test destinations")
        check(AppLanguage.system.isEnglish(preferred: ["en-US"]), "English system")
        check(!AppLanguage.system.isEnglish(preferred: ["zh-Hans-CN"]), "Chinese system")
        check(AppLanguage.system.isEnglish(preferred: ["fr-FR"]), "fallback for unsupported languages")
        check(AppLanguage.saved(in: box) == .system, "initial language")
        let savedPins = tmp.watch.saved
        let savedIDs = tmp.selected
        tmp.language = .en
        check(tr("抖音") == "Douyin" && tr("小红书") == "RedNote", "localized service names")
        check(tr("地址匹配") == "IP match" && tr("未捕捉到") == "Not seen", "localized results")
        check(
            dyVisit.matches("direct") && Favorite.fromHost("www.xiaohongshu.com")!.matches("rednote"),
            "bilingual search")
        check(relayTitle("209 · Tokyo2") == "Tokyo 2", "localized relay")
        check(placeTitle("中国 · 湖南 · 长沙") == "China · Hunan · Changsha", "city names")
        check(tr("custom.example") == "custom.example", "keep external names")
        check(
            Target.supported.allSatisfy { tr($0.title).unicodeScalars.allSatisfy { $0.isASCII } },
            "English catalog")
        check(Meter(start: false, defaults: box).language == .en, "English persists")
        check(row("api.ipify.org", route, 5, "probe", "ViaGlance").isProbe, "skip renamed app probes")
        tmp.language = .zh
        check(tr("抖音") == "抖音" && tr("地址匹配") == "地址匹配", "switch back")
        check(tmp.watch.saved == savedPins && tmp.selected == savedIDs, "pins and test selection survive")
        check(Meter(start: false, defaults: box).language == .zh, "Chinese persists")
        tmp.language = .system
        check(AppLanguage.saved(in: box) == .system, "reset to system")
        print("PASS", passed)
    }
}
extension Tracker {
    var samplesForTest: Bool { points.last?.down == 450 && points.last?.up == 40 }
}
