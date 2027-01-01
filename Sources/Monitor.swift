import AppKit
import SwiftUI

struct Snapshot {
    var config = Setup(), link = Link(), connected = false, data = [Reading](), validAt: Date?
    var events = [Visit](), samples = [Sample]()
    var checking = false, pending = false
    var needsFixed = false
    var cn: Verdict { Verdict(list: data.filter { checkerHosts.prefix(2).contains($0.site) }) }
    var away: Verdict { Verdict(list: data.filter { !checkerHosts.prefix(2).contains($0.site) }) }
    var id: String { config.id + ";" + link.id + ";" + String(connected) }
    var fixed: Bool { config.isFixed && connected }
    func address(for item: Visit) -> String? {
        if item.id.host.contains(":") || !connected { return nil }
        for result in [cn, away] where result.covers(item.route, item.id.via) { return result.unique }
        return nil
    }
}
final class Sampler {
    private let queue = DispatchQueue(label: "local.outlet.sample", qos: .utility)
    private var clock: DispatchSourceTimer?
    private var state = Snapshot(), tracker = Tracker()
    private var lastCheck = Date.distantPast, lastConfig = Date.distantPast, lastTick = Date.distantPast
    private var serial = 0, config = Setup(), link = Link()
    private var refreshRequested = true
    private var lastIdentity = ""
    private var nextEarliest = Date.distantPast
    private var waitingForFirst = true
    private var allowedSystem = false
    var delivery: ((Snapshot) -> Void)?
    func start() {
        queue.async { [self] in
            let timer = DispatchSource.makeTimerSource(queue: self.queue)
            timer.schedule(deadline: .now(), repeating: .milliseconds(500), leeway: .milliseconds(100))
            timer.setEventHandler { [weak self] in self?.tick() }
            self.clock = timer
            timer.resume()
        }
    }
    func force(manual: Bool = true) {
        queue.async {
            if manual && !self.state.connected { self.allowedSystem = true }
            self.refreshRequested = true
            self.lastConfig = .distantPast
            self.nextEarliest = .distantPast
            self.tick()
        }
    }
    func reset() {
        queue.async {
            self.lastIdentity = ""
            self.lastConfig = .distantPast
            self.tick()
        }
    }
    private func deliver() {
        let value = state
        DispatchQueue.main.async { [weak self] in self?.delivery?(value) }
    }
    private func tick() {
        let now = Date()
        if now.timeIntervalSince(lastTick) > 6 {
            lastIdentity = ""
            lastConfig = .distantPast
        }
        lastTick = now
        if now.timeIntervalSince(lastConfig) >= 2 || refreshRequested {
            config = Setup.current()
            link = Link.current()
            lastConfig = now
        }
        let raw = config.available ? readLocal("/connections") : nil
        state.connected = raw != nil
        state.link = link
        state.config = config
        let changed = state.id != lastIdentity
        if changed {
            lastIdentity = state.id
            serial += 1
            state.checking = false
            state.data = []
            state.validAt = nil
            lastCheck = .distantPast
            tracker = Tracker()
            if !waitingForFirst { nextEarliest = now.addingTimeInterval(1.3) }
            waitingForFirst = false
        }
        tracker.retention = Double(
            [1, 3, 5, 10].contains(UserDefaults.standard.integer(forKey: "historyMinutes"))
                ? UserDefaults.standard.integer(forKey: "historyMinutes") * 60 : 180)
        if let raw = raw {
            tracker.add(
                rows(raw), down: (raw["downloadTotal"] as? NSNumber)?.int64Value ?? 0,
                up: (raw["uploadTotal"] as? NSNumber)?.int64Value ?? 0, now: now)
        } else {
            if !changed && lastConfig != now {
                // Adapter counters are used only when a local Clash API is unavailable.
                link = Link.current()
            }
            tracker.add([], down: link.down, up: link.up, now: now)
        }
        state.samples = tracker.points
        state.events = tracker.recent
        let wasPaused = state.needsFixed
        state.needsFixed = UserDefaults.standard.bool(forKey: "onlyFixedProfile") && !state.fixed
        if wasPaused != state.needsFixed {
            serial += 1
            state.checking = false
            state.validAt = nil
            state.data = []
            lastCheck = .distantPast
            allowedSystem = false
        }
        let canProbe = !state.needsFixed && (state.connected || (allowedSystem && !config.available))
        let delay = (UserDefaults.standard.object(forKey: "probeSeconds") as? Int) ?? 60
        let due =
            refreshRequested || lastCheck == .distantPast
            || (delay > 0 && now.timeIntervalSince(lastCheck) >= Double(delay))
        state.pending = canProbe && due && !state.checking
        if canProbe && due && !state.checking && now >= nextEarliest {
            state.pending = false
            state.checking = true
            lastCheck = now
            state.data = []
            state.validAt = nil
            let setup = config
            let stamp = serial
            let ident = state.id
            if !setup.available { allowedSystem = false }
            DispatchQueue.global(qos: .utility).async {
                let measurements = scan(setup, withLocation: !UserDefaults.standard.bool(forKey: "skipGeo"))
                self.queue.async {
                    guard self.serial == stamp && self.state.id == ident else { return }
                    let final = Setup.current()
                    let endLink = Link.current()
                    if final.id != setup.id || endLink.id != self.state.link.id {
                        self.lastConfig = .distantPast
                        self.lastIdentity = ""
                        self.tick()
                        return
                    }
                    self.state.checking = false
                    self.state.data = measurements
                    self.state.validAt = Date()
                    self.deliver()
                }
            }
        }
        refreshRequested = false
        deliver()
    }
}
final class Meter: ObservableObject {
    @Published var language: AppLanguage {
        didSet {
            guard language != oldValue else { return }
            AppLanguage.current = language
            storage.set(language.rawValue, forKey: AppLanguage.key)
            NotificationCenter.default.post(name: AppLanguage.changed, object: nil)
        }
    }
    @Published var snapshot = Snapshot()
    @Published var hidden = UserDefaults.standard.bool(forKey: "conceal")
    @Published var reference = UserDefaults.standard.string(forKey: "exitDigest") ?? ""
    @Published var query = ""
    @Published var filter = 0
    @Published var opened: VisitKey? = nil
    private let sampler = Sampler()
    @Published var watch: WatchList
    @Published var onlyWatched = false
    @Published var settingsTab = 0
    @Published var page = 0
    @Published var checkingIDs = Set<String>()
    @Published var focusID: String?
    var testing: Bool { !checkingIDs.isEmpty }
    @Published var selected = Set(Target.list.prefix(5).map(\.id))
    @Published var testMessage = ""
    var displayMessage: String {
        if testing, checkingIDs.count == 1,
            let site = Target.supported.first(where: { checkingIDs.contains($0.id) })
        {
            return lang("正在检测 ", "Checking ") + tr(site.title) + "…"
        }
        if testMessage.hasPrefix("已选择 ") {
            return lang(testMessage, "Selected pins: " + String(selected.count))
        }
        return tr(testMessage)
    }
    @Published var report: Report?
    @Published var partial = false
    private let storage: UserDefaults
    init(start: Bool = true, defaults: UserDefaults = .standard) {
        storage = defaults
        language = AppLanguage.saved(in: defaults)
        AppLanguage.current = AppLanguage.saved(in: defaults)
        partial = (defaults.object(forKey: "middleMask") as? Bool) ?? true
        hidden = defaults.bool(forKey: "conceal")
        watch = WatchList(defaults.stringArray(forKey: "watchedServices") ?? [])
        guard start else { return }
        sampler.delivery = { [weak self] x in
            guard let self = self else { return }
            if let k = self.opened, !x.events.contains(where: { $0.groupKey == k }) { self.opened = nil }
            if self.report != nil && (x.id != self.snapshot.id || x.needsFixed || !x.connected) {
                self.report = nil
                self.testMessage = "网络已变化，请重新自检"
            }
            self.snapshot = x
        }
        sampler.start()
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(woke), name: NSWorkspace.didWakeNotification, object: nil)
    }
    @objc func woke() { sampler.reset() }
    func refresh() { sampler.force() }
    func toggleHide() {
        hidden.toggle()
        storage.set(hidden, forKey: "conceal")
        query = ""
    }
    func setReference(_ value: String) {
        report = nil
        testMessage = ""
        reference = value.isEmpty ? "" : fingerprint(value)
        UserDefaults.standard.set(reference, forKey: "exitDigest")
    }
    func persistWatch() {
        storage.set(watch.saved.map(\.id), forKey: "watchedServices")
        if watch.saved.isEmpty { onlyWatched = false }
    }
    func star(_ f: Favorite) {
        watch.toggle(f)
        persistWatch()
    }
    func move(_ f: Favorite, _ offset: Int) {
        watch.shift(f, offset)
        persistWatch()
    }
    func preferences(_ tab: Int) {
        settingsTab = tab
        page = 2
    }
    var visible: [Visit] {
        let grouped = Visit.grouped(
            snapshot.events.filter { x in
                (filter == 0 || (filter == 1 && x.route == .direct)
                    || (filter == 2 && (x.route == .fixed || x.route == .proxy))) && x.matches(query)
            })
        return watch.ranked(grouped, only: onlyWatched)
    }
}

extension Meter {
    var activeReport: Report? {
        guard let value = report, snapshot.id == value.id, snapshot.connected, !snapshot.needsFixed else {
            return nil
        }
        return value
    }
    var orderedTargets: [Target] {
        let picked = watch.saved.compactMap { f in Target.supported.first { $0.favorite == f } }
        let ids = Set(picked.map(\.id))
        return picked + Target.supported.filter { !ids.contains($0.id) }
    }
    func tasksFor(_ single: Target?) -> [Target] {
        if let single = single { return Target.supported.contains(single) ? [single] : [] }
        return orderedTargets.filter { selected.contains($0.id) }
    }
    func startTest(single: Target? = nil, jump: Bool = false) {
        let tasks = tasksFor(single)
        guard !testing, !tasks.isEmpty, snapshot.connected, !snapshot.needsFixed else { return }
        let initial = snapshot
        let ref = reference
        checkingIDs = Set(tasks.map(\.id))
        focusID = jump ? single?.id : nil
        if jump { page = 1 }
        testMessage = "核对公网出口和所选网站…"
        DispatchQueue.global(qos: .userInitiated).async {
            let value = selfCheck(targets: tasks, expected: initial, reference: ref)
            DispatchQueue.main.async {
                self.checkingIDs = []
                guard let value = value, value.id == self.snapshot.id, ref == self.reference,
                    !self.snapshot.needsFixed
                else {
                    self.report = nil
                    self.testMessage = "网络或对照地址有变化，请重新自检"
                    return
                }
                self.report = value.merged(with: self.activeReport)
                self.testMessage = ""
            }
        }
    }
    func chooseSaved() {
        let keys = Set(watch.saved.map(\.id))
        selected = Set(Target.supported.filter { keys.contains($0.favorite?.id ?? "") }.map(\.id))
        testMessage = selected.isEmpty ? "先在设置中关注常用服务" : "已选择 \(selected.count) 个支持自检的关注项"
    }
}
extension Meter {
    func masked(_ ip: String) -> String {
        if !hidden { return ip }
        let p = ip.components(separatedBy: ".")
        if partial && p.count == 4 && validIP(ip) { return p[0] + ".•••.•••." + p[3] }
        return "•••.•••.•••.•••"
    }
    func masking(_ middle: Bool) {
        partial = middle
        storage.set(middle, forKey: "middleMask")
    }
}
