import SwiftUI
import CryptoKit

/// 이름을 직접 정하기 전에 쓰던 계정
let oldAccounts = ["kang", "cha", "yoon"]
/// 지도를 열 때 보여줄 것: 기업 하나, 또는 누군가의 하루
struct MapGo: Hashable { var id: String?; var who: String?; var day: String? }

enum Tab: String { case sum, find, cal, map }

/// 라스베이거스 오늘. 출장 전이면 1/6, 끝나면 1/7
func tripDay() -> String {
    var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "America/Los_Angeles") ?? .current
    let p = c.dateComponents([.year, .month, .day], from: Date()), d = p.day ?? 6
    guard p.year == 2027, p.month == 1 else { return (p.year ?? 0) < 2027 ? "d6" : "d7" }
    return d < 4 ? "d6" : d > 7 ? "d7" : "d\(d)"
}
func boothDay() -> String { let d = tripDay(); return boothDays.contains(d) ? d : "d6" }

@MainActor final class Store: ObservableObject {
    @Published var tab: Tab = Tab(rawValue: UserDefaults.standard.string(forKey: "tab") ?? "") ?? .sum
    @Published var who: String = {
        let u = UserDefaults.standard, w = u.string(forKey: "who") ?? ""
        if oldAccounts.contains(w) || u.string(forKey: "acct") == w || u.bool(forKey: "readonly") { return w }
        if !w.isEmpty { u.set(w, forKey: "legacyWho"); u.set("", forKey: "who") }
        return ""
    }()
    /// 가입한 사람. 처음 정한 이름이 계정이고, 나중에 바꾼 이름은 names에
    @Published var accounts: [String] = []
    @Published var names: [String: String] = [:]
    private var created: [String: Double] = [:]
    /// 계정별 비번(4자리를 섞은 값), 동선, 다녀온 곳
    @Published var pins: [String: String] = [:]
    @Published var teamRoutes: [String: RouteState] = [:]
    @Published var teamSeen: [String: [String: Double]] = [:]
    private var teamDay: [String: [String: String]] = [:]
    @Published var ready = false
    @Published var data = Bundled()
    @Published var team: [String: [String: String]] = [:]
    @Published var meetings: [Meeting] = []
    @Published var changes: [ListChange] = []
    @Published var route = RouteState()
    @Published var history: [RouteSnapshot] = []
    @Published var seen: [String: Double] = [:]
    @Published var toast = ""
    @Published var undo: (() -> Void)?
    @Published var online = true
    @Published var focus: String? = UserDefaults.standard.string(forKey: "focus")
    @Published var lastSync: Date?
    @Published var today = tripDay()
    /// 일정 탭을 이 날짜로 열기
    @Published var calDay: String?

    private var exMap: [String: Exhibitor] = [:]
    private var listOps: [String: [String: Bool]] = ["s": [:], "i": [:]]
    private var log: [[String: Any]] = []
    private var pending: [[String: Any]] = []
    private var loaded = false, dirty = false
    private var saveTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?
    private let readonly = UserDefaults.standard.bool(forKey: "readonly")
    private let demo = UserDefaults.standard.bool(forKey: "demo")
    private let device: String = {
        if let d = UserDefaults.standard.string(forKey: "dev") { return d }
        let d = "ios" + String(UUID().uuidString.prefix(6)); UserDefaults.standard.set(d, forKey: "dev"); return d
    }()
    private let logURL = "https://docs.google.com/spreadsheets/d/1ve8ohnSDJoEwkh-Ewt-2o8ju33VB9NoCjJNCjBXucHA/gviz/tq?tqx=out:csv&gid=385290737"
    private let postURL = "https://docs.google.com/forms/d/e/1FAIpQLSerdWUIUF29blKJQDkCvIIvKr4gK0RgFZbRBgrQ9_OiVCZtjw/formResponse"
    private let entry = "entry.1635719893"

    // MARK: startup
    func start() async {
        let d = await Task.detached(priority: .userInitiated) { Bundled.load() }.value
        data = d
        exMap = Dictionary(d.ex.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        pending = Self.read("pending") as? [[String: Any]] ?? []
        log = Self.read("log") as? [[String: Any]] ?? []
        loadLocalRoute()
        rebuild()
        ready = true
        await sync()
        if demo { if route.count == 0 { assign(listed("s", ""), to: "d6") }; rebuild() }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(15))
            await sync()
        }
    }
    func setWho(_ n: String) {
        saveTask?.cancel(); undo = nil; toast = ""
        if dirty { pushRoute() }
        who = n; UserDefaults.standard.set(n, forKey: "who"); UserDefaults.standard.set(n, forKey: "acct")
        loaded = false; dirty = false
        loadLocalRoute(); rebuild()
        Task { await sync() }
    }
    // MARK: 계정
    private static func hash(_ a: String, _ pin: String) -> String { SHA256.hash(data: Data("ces2027|\(a)|\(pin)".utf8)).map { String(format: "%02x", $0) }.joined() }
    static func clean(_ n: String) -> String { String(n.trimmingCharacters(in: .whitespacesAndNewlines).precomposedStringWithCanonicalMapping.prefix(10)) }
    func nm(_ a: String) -> String { names[a] ?? a }
    /// 이 이름을 쓰는 계정
    func find(_ n: String) -> String? {
        let k = norm(Self.clean(n))
        return accounts.first { norm(nm($0)) == k } ?? accounts.first { norm($0) == k }
    }
    func rename(_ n: String) {
        let t = Self.clean(n)
        if norm(t).isEmpty { say("이름을 입력하세요"); return }
        if let o = find(t), o != who { say("이미 사용 중인 이름입니다"); return }
        send(["kind": "name", "n": t]); say("이름을 변경했습니다")
    }
    /// 가입 전에 같은 이름으로 남은 옛 기록은 쓰지 않음
    private func own(_ o: [String: Any], _ a: String) -> Bool { oldAccounts.contains(a) || ts(o) >= (created[a] ?? 0) }
    /// 이름으로 쓰던 때 이 폰에 담아둔 동선
    var legacy: RouteState? {
        let n = UserDefaults.standard.string(forKey: "legacyWho") ?? ""
        guard !n.isEmpty, let j = Self.read("route_" + norm(n)) as? [String: Any] else { return nil }
        let r = RouteState(j); return r.count > 0 ? r : nil
    }
    func login(_ a: String, _ pin: String, bring: Bool) -> Bool {
        let h = Self.hash(a, pin)
        if let p = pins[a], p != h { return false }
        let first = pins[a] == nil, old = bring ? legacy : nil
        let went = Array((UserDefaults.standard.dictionary(forKey: "seen") ?? [:]).keys)
        setWho(a)
        if first { send(["kind": "pin", "h": h]) }
        if let old, route.count == 0, (teamRoutes[a]?.count ?? 0) == 0 {
            route = old; saveRoute()
            if !went.isEmpty { visit(went, true) }
            UserDefaults.standard.removeObject(forKey: "legacyWho")
        }
        return true
    }
    func changePin(_ pin: String) { send(["kind": "pin", "h": Self.hash(who, pin)]); say("비밀번호를 변경했습니다") }
    /// 팀원이 비밀번호를 잊었을 때. 동선은 그대로
    func resetPin(_ a: String) { send(["kind": "pin", "for": a, "h": ""]); say("\(nm(a)) 비밀번호를 초기화했습니다") }
    var people: [String] { [who] + others }
    var others: [String] { accounts.filter { $0 != who } }
    func routeOf(_ a: String) -> RouteState { a == who ? route : teamRoutes[a] ?? RouteState() }
    func seenBy(_ a: String, _ id: String) -> Bool { a == who ? isSeen(id) : teamSeen[a]?[id] != nil }
    /// 다른 사람이 이 기업에 가는지
    func mates(_ id: String) -> [(who: String, text: String)] {
        others.compactMap { a in
            if teamSeen[a]?[id] != nil { return (nm(a), "방문완료") }
            return teamDay[a]?[id].map { (nm(a), dayLabel($0)) }
        }
    }
    private func loadLocalRoute() {
        route = RouteState()
        if let j = Self.read("route_" + norm(who)) as? [String: Any] { route = RouteState(j) }
    }
    private var localTS: Double {
        get { UserDefaults.standard.double(forKey: "routeTS_" + norm(who)) }
        set { UserDefaults.standard.set(newValue, forKey: "routeTS_" + norm(who)) }
    }

    // MARK: files
    nonisolated static func file(_ n: String) -> URL { URL.applicationSupportDirectory.appending(path: n + ".json") }
    nonisolated static func read(_ n: String) -> Any? { (try? Data(contentsOf: file(n))).flatMap { try? JSONSerialization.jsonObject(with: $0) } }
    nonisolated static func write(_ n: String, _ v: Any) {
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        if let d = try? JSONSerialization.data(withJSONObject: v) { try? d.write(to: file(n), options: .atomic) }
    }

    // MARK: sync (웹과 같은 공유 기록)
    func sync() async {
        let t = tripDay(); if t != today { today = t }
        guard ready, let u = URL(string: logURL + "&_=" + String(Int(nowMS()))) else { return }
        do {
            var rq = URLRequest(url: u); rq.cachePolicy = .reloadIgnoringLocalCacheData; rq.timeoutInterval = 15
            let (d, r) = try await URLSession.shared.data(for: rq)
            guard (r as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let ops = await Task.detached { Self.parse(d) }.value
            guard !ops.isEmpty else { throw URLError(.cannotParseResponse) }
            online = true; lastSync = Date()
            let have = Set(ops.map(Self.opKey))
            let left = pending.filter { !have.contains(Self.opKey($0)) }
            if left.count != pending.count { pending = left; Self.write("pending", pending) }
            let stale = pending.filter { nowMS() - ts($0) > 60_000 }
            if !stale.isEmpty { Task { for o in stale { _ = await post(o) } } }
            if ops.count != log.count || !loaded { log = ops; Self.write("log", ops); rebuild() }
            adopt()
        } catch { online = false }
    }
    nonisolated static func opKey(_ o: [String: Any]) -> String { String((o["ts"] as? NSNumber)?.int64Value ?? 0) + "|" + (o["by"] as? String ?? "") }
    nonisolated static func parse(_ d: Data) -> [[String: Any]] {
        var out: [[String: Any]] = [], col = 0, q = false, cell: [UInt8] = []
        let b = [UInt8](d); var i = 0
        func flush() { if col == 1, let j = try? JSONSerialization.jsonObject(with: Data(cell)) as? [String: Any] { out.append(j) }; cell.removeAll(keepingCapacity: true) }
        while i < b.count {
            let c = b[i]
            if q {
                if c == 34 { if i + 1 < b.count && b[i + 1] == 34 { cell.append(34); i += 1 } else { q = false } } else { cell.append(c) }
            } else if c == 34 { q = true } else if c == 44 { flush(); col += 1 } else if c == 10 { flush(); col = 0 } else if c != 13 { cell.append(c) }
            i += 1
        }
        flush(); return out
    }
    private func adopt() {
        let mine = log.filter { $0["kind"] as? String == "route3" && $0["by"] as? String == who && own($0, who) }
        let last = mine.max { ts($0) < ts($1) }
        if let last, let st = last["state"] as? [String: Any] {
            let r = RouteState(st)
            if ts(last) > localTS || (!loaded && route.count == 0 && r.count > 0) {
                route = r; localTS = ts(last); Self.write("route_" + norm(who), r.json); dirty = false
            }
        }
        if !loaded, route.count > 0, localTS > (last.map(ts) ?? 0) { dirty = true }
        loaded = true
        if dirty { pushRoute() }
    }
    private func ts(_ o: [String: Any]) -> Double { (o["ts"] as? NSNumber)?.doubleValue ?? 0 }
    private func rebuild() {
        var keys = Set<String>()
        let all = (log + pending).filter { keys.insert(Self.opKey($0) + ($0["kind"] as? String ?? "")).inserted }.sorted { ts($0) < ts($1) }
        var tm: [String: [String: String]] = [:], lo: [String: [String: Bool]] = ["s": [:], "i": [:]], mt: [String: Meeting] = [:], ch: [ListChange] = [], hs: [RouteSnapshot] = []
        var gr: [String: [String: String]] = ["s": [:], "i": [:]]
        var pn: [String: String] = [:], rt: [String: RouteState] = [:], vs: [String: [String: Double]] = [:]
        var ac: [String] = [], cr: [String: Double] = [:], nn: [String: String] = [:]
        for o in all where o["kind"] as? String == "pin" {
            if let a = o["for"] as? String ?? o["by"] as? String, cr[a] == nil { cr[a] = ts(o); ac.append(a) }
        }
        if !who.isEmpty && !ac.contains(who) { ac.append(who) }
        if demo && !ac.contains("cha") { ac.append("cha") }
        created = cr
        for o in all {
            switch o["kind"] as? String {
            case "base": if let t = o["t"] as? [String: [String: Any]] { tm = t.mapValues { $0.compactMapValues { $0 as? String } } }
            case "listop":
                guard let l = o["l"] as? String, let n = o["n"] as? String else { continue }
                let add = o["op"] as? String == "add"
                lo[l, default: [:]][norm(n)] = add
                ch.append(ListChange(id: Self.opKey(o), list: l, name: n, by: o["by"] as? String ?? "", add: add, ts: ts(o)))
            case "grade":
                guard let l = o["l"] as? String, let g = o["g"] as? String, let ids = o["ids"] as? [String] else { continue }
                for id in ids {
                    lo[l, default: [:]][id] = !g.isEmpty
                    if !g.isEmpty { gr[l, default: [:]][id] = g }
                    ch.append(ListChange(id: Self.opKey(o) + id, list: l, name: ex(id).name, by: o["by"] as? String ?? "", add: !g.isEmpty, ts: ts(o), grade: g))
                }
            case "mtg":
                guard let j = o["m"] as? [String: Any], let id = j["id"] as? String else { continue }
                if o["op"] as? String == "del" { mt[id] = nil } else if let m = Meeting(j) { mt[id] = m }
            case "route3":
                guard let by = o["by"] as? String, ac.contains(by), own(o, by), let s = o["state"] as? [String: Any] else { continue }
                let r = RouteState(s); rt[by] = r
                if by == who { hs.append(RouteSnapshot(id: ts(o), state: r)) }
            case "pin":
                if let a = o["for"] as? String ?? o["by"] as? String, let h = o["h"] as? String { pn[a] = h.isEmpty ? nil : h }
            case "name":
                if let by = o["by"] as? String, ac.contains(by), let n = o["n"] as? String, !n.isEmpty { nn[by] = n }
            case "visit":
                guard let by = o["by"] as? String, let ids = o["ids"] as? [String] else { continue }
                let on = o["on"] as? Bool ?? true
                for id in ids { vs[by, default: [:]][id] = on ? ts(o) : nil }
            default: break
            }
        }
        for (l, m) in lo {
            for (id, on) in m {
                if !on { tm[id]?[l] = "" } else if let g = gr[l]?[id] { tm[id, default: [:]][l] = g == "-" ? "" : g }
            }
        }
        if demo && rt["cha"] == nil { rt["cha"] = route }
        accounts = ac; names = nn; pins = pn; teamRoutes = rt; teamSeen = vs; seen = vs[who] ?? [:]
        teamDay = rt.mapValues { r in
            var d: [String: String] = [:]
            for s in r.pool { d[s.id] = "pool" }
            for k in dayKeys { for s in r.days[k] ?? [] { d[s.id] = k } }
            return d
        }
        team = tm; listOps = lo; changes = ch.reversed(); history = hs.reversed()
        meetings = mt.values.sorted { ($0.d + $0.s) < ($1.d + $1.s) }
    }
    private func post(_ o: [String: Any]) async -> Bool {
        if readonly { return true }
        guard let j = try? JSONSerialization.data(withJSONObject: o), let s = String(data: j, encoding: .utf8),
              let e = s.addingPercentEncoding(withAllowedCharacters: .alphanumerics), let u = URL(string: postURL) else { return false }
        var r = URLRequest(url: u); r.httpMethod = "POST"; r.timeoutInterval = 15
        r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        r.httpBody = Data((entry + "=" + e).utf8)
        guard let (_, resp) = try? await URLSession.shared.data(for: r) else { return false }
        return (resp as? HTTPURLResponse)?.statusCode == 200
    }
    private func send(_ o: [String: Any]) {
        var x = o; x["by"] = who.isEmpty ? "?" : who; x["ts"] = max(nowMS(), (pending.map(ts).max() ?? 0) + 1)
        pending.append(x); Self.write("pending", pending); rebuild()
        let msg = x
        Task { if !(await post(msg)) { say("오프라인 · 연결되면 자동 공유") } }
    }
    private func saveRoute() {
        localTS = nowMS(); dirty = true
        Self.write("route_" + norm(who), route.json)
        saveTask?.cancel()
        saveTask = Task { try? await Task.sleep(for: .seconds(1.5)); if !Task.isCancelled { pushRoute() } }
    }
    private func pushRoute() {
        guard !who.isEmpty, loaded, dirty else { return }
        dirty = false
        let o: [String: Any] = ["kind": "route3", "state": route.json, "by": who, "ts": localTS, "dev": device]
        Task { if !(await post(o)) { dirty = true } }
    }

    // MARK: lookups
    func ex(_ n: String) -> Exhibitor {
        let k = norm(n)
        return exMap[k] ?? Exhibitor(id: k, name: n, country: "", area: "", booth: "", tags: "", cats: "", intro: "", zone: "X", key: k)
    }
    func info(_ e: Exhibitor) -> [String: String] { team[e.id] ?? [:] }
    func onList(_ k: String, _ e: Exhibitor) -> Bool { listOps[k]?[e.id] ?? !(team[e.id]?[k] ?? "").isEmpty }
    func rank(_ e: Exhibitor) -> Int {
        let t = info(e); let v = ["s", "i", "c", "t"].compactMap { t[$0] }.joined()
        return v.contains("상") ? 0 : v.contains("중") ? 1 : v.contains("하") ? 2 : onList("s", e) || onList("i", e) ? 3 : 9
    }
    func dayOf(_ id: String) -> String? {
        for d in dayKeys where route.days[d]?.contains(where: { $0.id == id }) == true { return d }
        return route.pool.contains { $0.id == id } ? "pool" : nil
    }
    /// 윈은 층이 갈려서 층 이름까지
    func area(_ e: Exhibitor) -> String {
        if e.zone == "WY", let h = loc(e)?.hall { if h == "PP" { return "윈 Lower Level" }; if h == "QQ" { return "윈 Upper Level" } }
        return zoneNames[e.zone] ?? "기타"
    }
    func place(_ e: Exhibitor) -> String {
        let b = e.booth.split(separator: ",").first.map(String.init) ?? ""
        return [area(e), b].filter { !$0.isEmpty }.joined(separator: " · ")
    }
    func loc(_ e: Exhibitor) -> Loc? {
        var other: Loc?
        for t in e.booth.split(whereSeparator: { $0 == "," || $0 == ";" }) {
            guard let c = data.booths[t.trimmingCharacters(in: .whitespaces)] else { continue }
            if let m = c.first(where: { (hallZone[$0.hall] ?? "AR") == e.zone }) { return m }
            if other == nil { other = c.first }
        }
        return data.suites[e.id] ?? other
    }
    /// 예전에 1/5에 담아둔 게 있으면 옮길 수 있게 그때만 보여줌
    var routeDays: [String] { (route.days["d5"]?.isEmpty == false ? ["d5"] : []) + boothDays }
    func isSeen(_ id: String) -> Bool { seen[id] != nil }
    /// 아직 가입 안 한 사람이 참석자에 있으면 놓치지 않게 모두에게 보여줌
    func goes(_ a: String, _ m: Meeting) -> Bool { m.att.isEmpty || m.att.contains(a) || m.att.contains { !accounts.contains($0) } }
    var myMeetings: [Meeting] { meetings.filter { goes(who, $0) } }
    func meetings(of a: String, on d: String) -> [Meeting] { meetings.filter { $0.d == d && goes(a, $0) } }
    func meetings(on d: String) -> [Meeting] { meetings(of: who, on: d) }

    // MARK: actions
    func say(_ s: String, undo u: (() -> Void)? = nil) {
        toast = s; undo = u; toastTask?.cancel()
        toastTask = Task { try? await Task.sleep(for: .seconds(u == nil ? 2 : readonly ? 90 : 6)); if !Task.isCancelled { toast = ""; undo = nil } }
    }
    func runUndo() { let u = undo; undo = nil; u?(); say("되돌렸습니다") }
    /// 방문완료·해제. 여러 곳 한 번에
    func mark(_ ids: [String], _ on: Bool) {
        let change = ids.filter { isSeen($0) != on }
        guard let one = change.first else { return }
        visit(change, on)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        say((change.count == 1 ? ex(one).name : "\(change.count)곳") + (on ? " 방문완료" : " 완료 취소")) { [weak self] in self?.visit(change, !on) }
    }
    private func visit(_ ids: [String], _ on: Bool) {
        for k in stride(from: 0, to: ids.count, by: 40) { send(["kind": "visit", "ids": Array(ids[k..<min(k + 40, ids.count)]), "on": on]) }
    }
    func toggleSeen(_ id: String) { mark([id], !isSeen(id)) }
    private func back(_ old: RouteState) -> () -> Void { { [weak self] in self?.route = old; self?.saveRoute() } }
    /// day: d5·d6·d7·pool, nil이면 동선에서 빼기
    func assign(_ ids: [String], to day: String?) {
        let set = Set(ids)
        guard !set.isEmpty else { return }
        let old = route
        for d in dayKeys { route.days[d]?.removeAll { set.contains($0.id) } }
        route.pool.removeAll { set.contains($0.id) }
        if let day {
            let new = ids.map { i -> Stop in let e = ex(i); let r = rank(e); return Stop(n: e.name, dur: r == 0 ? 25 : r == 2 ? 10 : 15) }
            if day == "pool" { route.pool += new } else { route.days[day, default: []] += new; optimize(day) }
        }
        saveRoute()
        say(day == nil ? "\(ids.count)곳 제외" : "\(ids.count)곳 \(dayLabel(day!))에 추가", undo: back(old))
    }
    func reoptimize(_ d: String) { let old = route; optimize(d); saveRoute(); say("추천 순서로 정렬했습니다", undo: back(old)) }
    func shift(_ d: String, _ i: Int, _ by: Int) {
        guard var a = route.days[d], a.indices.contains(i), a.indices.contains(i + by) else { return }
        a.swapAt(i, i + by); route.days[d] = a; saveRoute()
    }
    func moveStop(_ d: String, _ i: Int, to j: Int) {
        guard var a = route.days[d], a.indices.contains(i), a.indices.contains(j) else { return }
        let old = route, x = a.remove(at: i); a.insert(x, at: j); route.days[d] = a; saveRoute(); say("순서를 변경했습니다", undo: back(old))
    }
    func restore(_ s: RouteSnapshot) { let old = route; route = s.state; saveRoute(); say("이전 동선으로 되돌렸습니다", undo: back(old)) }
    func setList(_ k: String, _ e: Exhibitor, _ on: Bool) { send(["kind": "listop", "l": k, "n": e.name, "op": on ? "add" : "rm"]) }
    /// 상·중·하, "-"는 등급 없이 리스트에만, ""는 리스트에 없음
    func gradeOf(_ k: String, _ e: Exhibitor) -> String {
        guard onList(k, e) else { return "" }
        let g = info(e)[k] ?? ""
        return g.isEmpty ? "-" : g
    }
    func setGrade(_ k: String, _ ids: [String], _ g: String) {
        let change = ids.filter { gradeOf(k, ex($0)) != g }
        guard let one = change.first else { return }
        let old = Dictionary(grouping: change, by: { gradeOf(k, ex($0)) })
        sendGrade(k, change, g)
        let name = change.count == 1 ? ex(one).name : "\(change.count)곳", list = k == "s" ? "전략" : "투자"
        say(g.isEmpty ? "\(name) \(list) 리스트에서 제외" : "\(name) \(list) \(g)") { [weak self] in for (p, a) in old { self?.sendGrade(k, a, p) } }
    }
    private func sendGrade(_ k: String, _ ids: [String], _ g: String) {
        for i in stride(from: 0, to: ids.count, by: 40) { send(["kind": "grade", "l": k, "g": g, "ids": Array(ids[i..<min(i + 40, ids.count)])]) }
    }
    func save(_ m: Meeting) { send(["kind": "mtg", "op": "set", "m": m.json]); say("미팅을 저장했습니다") }
    func delete(_ m: Meeting) { send(["kind": "mtg", "op": "del", "m": ["id": m.id]]) }

    // MARK: route
    private struct Ev { let id, title, s, e, z, place: String; let m: Meeting? }
    private func events(_ d: String) -> [Ev] {
        let own = route.ev.compactMap { x -> Ev? in
            guard x["d"] as? String == d, let s = x["s"] as? String else { return nil }
            return Ev(id: "ev" + String(describing: x["id"] ?? s), title: x["n"] as? String ?? "일정", s: s, e: x["e"] as? String ?? s, z: x["z"] as? String ?? "X", place: x["place"] as? String ?? "", m: nil)
        }
        let ms = meetings(on: d).map { m in Ev(id: m.id, title: m.title.isEmpty ? "미팅" : m.title, s: m.s, e: m.e.isEmpty ? m.s : m.e, z: m.n.isEmpty ? "X" : ex(m.n).zone, place: m.place, m: m) }
        return (own + ms).sorted { minutes($0.s) < minutes($1.s) }
    }
    private func plan(_ d: String, _ items: [Stop], _ evs: [Ev]) -> (rows: [TimelineRow], end: Double, move: Double) {
        let tt = route.t[d] as? [String: Any]
        var t = minutes(tt?["s"] as? String ?? (d == "d7" ? "09:00" : "10:00")), z = "HO", mv = 0.0, k = 0, rows: [TimelineRow] = []
        func put(_ e: Ev) {
            let m = moveTime(z, e.z); mv += m; t = max(t + m, minutes(e.s), minutes(e.e)); z = e.z
            rows.append(TimelineRow(id: e.id, zone: e.z, kind: .event(title: e.title, start: e.s, end: e.e, place: e.place, meeting: e.m)))
        }
        for (i, s) in items.enumerated() {
            let e = ex(s.n); var m = moveTime(z, e.zone)
            while k < evs.count && t + m + s.dur > minutes(evs[k].s) { put(evs[k]); k += 1; m = moveTime(z, e.zone) }
            t += m + s.dur; mv += m; z = e.zone
            rows.append(TimelineRow(id: s.id, zone: e.zone, kind: .stop(i, s, e)))
        }
        while k < evs.count { put(evs[k]); k += 1 }
        return (rows, t, mv)
    }
    func timeline(_ d: String) -> [TimelineRow] { plan(d, route.days[d] ?? [], events(d)).rows }
    private func optimize(_ d: String) {
        guard let list = route.days[d], list.count > 1 else { return }
        let done = list.filter { isSeen($0.id) }, todo = list.filter { !isSeen($0.id) }
        var by: [String: [Stop]] = [:]
        for s in todo { by[ex(s.n).zone, default: []].append(s) }
        let start = done.last.map { ex($0.n) }
        for (z, g) in by {
            var rest = g.compactMap { s in loc(ex(s.n)).map { (s, $0.c) } }
            let no = g.filter { loc(ex($0.n)) == nil }
            var out: [Stop] = []
            var cur = start?.zone == z ? start.flatMap { loc($0)?.c } : nil
            while !rest.isEmpty {
                let i: Int
                if let c = cur { i = rest.indices.min { hypot(rest[$0].1.x - c.x, rest[$0].1.y - c.y) < hypot(rest[$1].1.x - c.x, rest[$1].1.y - c.y) }! }
                else { i = rest.indices.min { rest[$0].1.y * 0.2 + rest[$0].1.x < rest[$1].1.y * 0.2 + rest[$1].1.x }! }
                let p = rest.remove(at: i); out.append(p.0); cur = p.1
            }
            by[z] = out + no
        }
        let first = start.map { by[$0.zone] == nil ? [] : [$0.zone] } ?? []
        let others = zoneSeq.filter { by[$0] != nil && !first.contains($0) }
        let evs = events(d)
        func perms(_ a: [String]) -> [[String]] {
            a.count <= 1 ? [a] : a.indices.flatMap { i in var r = a; let x = r.remove(at: i); return perms(r).map { [x] + $0 } }
        }
        let options = evs.isEmpty || others.count > 6 ? [others] : perms(others)
        var best = list, score = Double.infinity
        for o in options {
            let c = done + (first + o).flatMap { by[$0] ?? [] }
            let p = plan(d, c, evs); let v = p.end + p.move * 0.5
            if v < score - 0.01 { score = v; best = c }
        }
        route.days[d] = best
    }
    /// 팀 리스트에서 아직 안 담은 곳. g가 비면 전체
    func listed(_ k: String, _ g: String) -> [String] { data.ex.filter { onList(k, $0) && (g.isEmpty || info($0)[k] == g) && dayOf($0.id) == nil }.map(\.id) }
}
