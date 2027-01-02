import SwiftUI
import CryptoKit

/// 이름을 직접 정하기 전에 쓰던 계정
let oldAccounts = ["kang", "cha", "yoon"]
let listNames = ["s": "전략", "i": "투자", "t": "TES"]
/// 지도를 열 때 보여줄 것: 기업 하나, 또는 누군가의 하루
struct MapGo: Hashable { var id: String?; var who: String?; var day: String?; var half: String?; var from: String? }
/// 기업 메모. 이 기기에만 저장
struct Note: Hashable { var text: String; var ts: Double }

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
    /// 내 리스트. 이 기기에만 저장
    @Published var lists: [MyList] = []
    @Published var ask: ListAsk?
    @Published var notes: [String: Note] = [:]
    /// 방금 만든 리스트를 지도에서 열기
    @Published var openList: String?

    private var exMap: [String: Exhibitor] = [:]
    private var listOps: [String: [String: Bool]] = ["s": [:], "i": [:], "t": [:]]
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
        keepMine()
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
        keepMine()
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
    /// 이 폰에서 로그인한 적 있는 계정. 비밀번호를 잊어도 본인이 다시 정할 수 있음
    private func keepMine() {
        let u = UserDefaults.standard, l = u.stringArray(forKey: "myAccounts") ?? []
        if !who.isEmpty && !l.contains(who) { u.set(l + [who], forKey: "myAccounts") }
    }
    func usedHere(_ a: String) -> Bool { (UserDefaults.standard.stringArray(forKey: "myAccounts") ?? []).contains(a) }
    func renew(_ a: String, _ pin: String) {
        guard usedHere(a) else { return }
        setWho(a); changePin(pin)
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
        lists = (Self.read("lists_" + norm(who)) as? [[String: Any]] ?? []).compactMap { MyList($0) }
        notes = (Self.read("notes_" + norm(who)) as? [String: [String: Any]] ?? [:]).compactMapValues { x in (x["t"] as? String).map { Note(text: $0, ts: (x["ts"] as? NSNumber)?.doubleValue ?? 0) } }
    }

    // MARK: 메모. 공유 기록으로 보내지 않음
    private func keepNotes(_ n: [String: Note]) { notes = n; Self.write("notes_" + norm(who), n.mapValues { ["t": $0.text, "ts": $0.ts] as [String: Any] }) }
    func setNote(_ id: String, _ t: String) {
        var n = notes
        if t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { if n.removeValue(forKey: id) == nil { return } }
        else { if n[id]?.text == t { return }; n[id] = Note(text: t, ts: nowMS()) }
        keepNotes(n)
    }
    func dropNote(_ id: String) {
        guard let old = notes[id] else { return }
        var n = notes; n[id] = nil; keepNotes(n)
        say("메모를 삭제했습니다") { [weak self] in guard let self else { return }; var b = self.notes; b[id] = old; self.keepNotes(b) }
    }
    /// 최근에 쓴 것부터
    var noteIDs: [String] { notes.sorted { $0.value.ts > $1.value.ts }.map(\.key) }
    func noteCopy(_ ids: [String]) -> String {
        ids.compactMap { i in notes[i].map { "■ " + ex(i).name + " (" + place(ex(i)) + ")\n" + $0.text.trimmingCharacters(in: .whitespacesAndNewlines) } }.joined(separator: "\n\n")
    }

    // MARK: 내 리스트
    private func setLists(_ l: [MyList]) { lists = l; Self.write("lists_" + norm(who), l.map(\.json)) }
    private func backLists(_ old: [MyList]) -> () -> Void { { [weak self] in self?.setLists(old) } }
    /// 전시장끼리 모이게
    private func byZone(_ ids: [String]) -> [String] {
        let z = ids.map { zoneSeq.firstIndex(of: ex($0).zone) ?? 99 }
        return ids.indices.sorted { z[$0] != z[$1] ? z[$0] < z[$1] : $0 < $1 }.map { ids[$0] }
    }
    func inList(_ l: String, _ id: String) -> Bool { lists.first { $0.id == l }?.ids.contains(id) == true }
    func nameList(_ a: ListAsk, _ typed: String) {
        let t = String(typed.trimmingCharacters(in: .whitespacesAndNewlines).prefix(20)), old = lists
        var l = lists
        if let e = a.edit {
            guard !t.isEmpty, let i = l.firstIndex(where: { $0.id == e }) else { return }
            l[i].name = t; setLists(l); return
        }
        let n = MyList(id: "l" + String(Int(nowMS())), name: t.isEmpty ? "내 리스트 \(l.count + 1)" : t, ids: byZone(a.ids))
        l.append(n); setLists(l)
        if a.open { openList = n.id }
        say(a.ids.isEmpty ? "'\(n.name)' 리스트를 만들었습니다" : "'\(n.name)'에 \(a.ids.count)곳 담음", undo: a.open ? nil : backLists(old))
    }
    func addTo(_ l: String, _ ids: [String]) {
        guard let i = lists.firstIndex(where: { $0.id == l }) else { return }
        let new = ids.filter { !lists[i].ids.contains($0) }, old = lists
        guard !new.isEmpty else { say("이미 '\(lists[i].name)'에 있습니다"); return }
        var x = lists; x[i].ids = byZone(x[i].ids + new); setLists(x)
        say("'\(x[i].name)'에 \(new.count)곳 담음", undo: backLists(old))
    }
    func dropFrom(_ l: String, _ ids: [String]) {
        guard let i = lists.firstIndex(where: { $0.id == l }) else { return }
        let old = lists; var x = lists
        x[i].ids.removeAll { ids.contains($0) }; setLists(x)
        say("'\(x[i].name)'에서 \(ids.count)곳 뺌", undo: backLists(old))
    }
    func flipList(_ l: String, _ id: String) { if inList(l, id) { dropFrom(l, [id]) } else { addTo(l, [id]) } }
    func deleteList(_ l: String) {
        let old = lists; guard let x = old.first(where: { $0.id == l }) else { return }
        setLists(old.filter { $0.id != l }); say("'\(x.name)' 삭제", undo: backLists(old))
    }
    /// 리스트에 있는 곳을 날짜 동선에도 담기. 이미 그날에 있는 곳은 그대로
    func sendList(_ l: String, to d: String) {
        guard let x = lists.first(where: { $0.id == l }) else { return }
        let ids = x.ids.filter { dayOf($0) != d }
        if ids.isEmpty { say("이미 모두 \(dayLabel(d))에 있습니다") } else { assign(ids, to: d) }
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
        var tm: [String: [String: String]] = [:], lo: [String: [String: Bool]] = ["s": [:], "i": [:], "t": [:]], mt: [String: Meeting] = [:], ch: [ListChange] = [], hs: [RouteSnapshot] = []
        var gr: [String: [String: String]] = ["s": [:], "i": [:], "t": [:]]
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
        guard !ids.isEmpty else { return }
        let old = route
        put(ids, day); saveRoute()
        say(day == nil ? "\(ids.count)곳 제외" : "\(ids.count)곳 \(dayLabel(day!))에 추가", undo: back(old))
    }
    /// 시트에 정해둔 날짜. 전시장마다 하루씩이고 나머지는 미정
    func sheetDay(_ e: Exhibitor) -> String {
        switch e.zone { case "LS", "LC", "LN", "LW", "WY": "d6"; case "VE", "FO", "WG": "d7"; default: "pool" }
    }
    /// 리스트에서 고른 곳을 한 번에. day가 비면 시트 날짜대로
    func fill(_ ids: [String], _ day: String) {
        guard !ids.isEmpty else { return }
        let old = route
        let g = Dictionary(grouping: ids) { day.isEmpty ? sheetDay(ex($0)) : day }
        for d in boothDays + ["pool"] { if let a = g[d] { put(a, d) } }
        calDay = (boothDays + ["pool"]).first { g[$0] != nil && $0 != "pool" }
        saveRoute(); say("\(ids.count)곳을 담았습니다", undo: back(old))
    }
    private func put(_ ids: [String], _ day: String?) {
        let set = Set(ids)
        for d in dayKeys where route.days[d]?.contains(where: { set.contains($0.id) }) == true {
            let am = (route.days[d] ?? []).prefix(cut(d, route)).filter { !set.contains($0.id) }.count
            route.days[d]?.removeAll { set.contains($0.id) }
            note(d, pin: halfPins(d).filter { !set.contains($0.key) }, from: startID(d).flatMap { set.contains($0) ? nil : $0 })
            setCut(d, am)
        }
        route.pool.removeAll { set.contains($0.id) }
        if let day {
            let new = ids.map { i -> Stop in let e = ex(i); let r = rank(e); return Stop(n: e.name, dur: r == 0 ? 25 : r == 2 ? 10 : 15) }
            if day == "pool" { route.pool += new } else { route.days[day, default: []] += new; optimize(day) }
        }
    }
    func reoptimize(_ d: String) { let old = route; note(d, pin: halfPins(d), from: nil); optimize(d); saveRoute(); say("추천 순서로 정렬했습니다", undo: back(old)) }
    func shift(_ d: String, _ i: Int, _ by: Int) { moveStop(d, i, to: i + by) }
    func moveStop(_ d: String, _ i: Int, to j: Int) {
        guard var a = route.days[d], a.indices.contains(i), a.indices.contains(j), i != j else { return }
        let old = route, c = cut(d, route), x = a.remove(at: i)
        a.insert(x, at: j); route.days[d] = a
        if (i < c) != (j < c) { var pin = halfPins(d); pin[x.id] = j < c ? "a" : "p"; note(d, pin: pin, from: startID(d)) }
        setCut(d, i < c && j >= c ? c - 1 : i >= c && j < c ? c + 1 : c)
        saveRoute(); say("순서를 변경했습니다", undo: back(old))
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
        let name = change.count == 1 ? ex(one).name : "\(change.count)곳", list = listNames[k] ?? ""
        say(g.isEmpty ? "\(name) \(list) 리스트에서 제외" : "\(name) \(list) \(g)") { [weak self] in for (p, a) in old { self?.sendGrade(k, a, p) } }
    }
    private func sendGrade(_ k: String, _ ids: [String], _ g: String) {
        for i in stride(from: 0, to: ids.count, by: 40) { send(["kind": "grade", "l": k, "g": g, "ids": Array(ids[i..<min(i + 40, ids.count)])]) }
    }
    func save(_ m: Meeting) { send(["kind": "mtg", "op": "set", "m": m.json]); say("미팅을 저장했습니다") }
    func delete(_ m: Meeting) { send(["kind": "mtg", "op": "del", "m": ["id": m.id]]) }

    // MARK: route
    private struct Ev { let id, title, s, e, z, place: String; let m: Meeting? }
    /// 기업에 부스가 없으면 적어둔 장소로
    private func meetZone(_ m: Meeting) -> String {
        let z = m.n.isEmpty ? "X" : ex(m.n).zone
        if z != "X" { return z }
        let names = [("웨스트홀", "LW"), ("센트럴", "LC"), ("노스홀", "LN"), ("사우스홀", "LS"), ("베네시안", "VE"), ("퐁텐블로", "FO"), ("윈", "WY"), ("웨스트게이트", "WG"), ("ARIA", "AR"), ("아리아", "AR")]
        return names.first { m.place.contains($0.0) }?.1 ?? "X"
    }
    private func events(_ d: String) -> [Ev] {
        let own = route.ev.compactMap { x -> Ev? in
            guard x["d"] as? String == d, let s = x["s"] as? String else { return nil }
            return Ev(id: "ev" + String(describing: x["id"] ?? s), title: x["n"] as? String ?? "일정", s: s, e: x["e"] as? String ?? s, z: x["z"] as? String ?? "X", place: x["place"] as? String ?? "", m: nil)
        }
        let ms = meetings(on: d).map { m in Ev(id: m.id, title: m.title.isEmpty ? "미팅" : m.title, s: m.s, e: m.e.isEmpty ? m.s : m.e, z: meetZone(m), place: m.place, m: m) }
        return (own + ms).sorted { minutes($0.s) < minutes($1.s) }
    }
    /// 캘린더로 보낼 것. 미팅은 하나씩, 부스는 오전·오후로 묶음. 모두 라스베이거스 시각
    func calItems() -> [CalItem] {
        var out: [CalItem] = []
        for d in allDays {
            for e in events(d) {
                guard let s = vegas(d, minutes(e.s)), var t = vegas(d, minutes(e.e)) else { continue }
                if t <= s { t = s.addingTimeInterval(3600) }
                out.append(CalItem(id: e.id, title: e.title, place: e.place, notes: "", start: s, end: t, free: false))
            }
            guard boothDays.contains(d) else { continue }
            let l = route.days[d] ?? [], c = cut(d, route), open = caps(d, []).s
            if let x = block(d, "오전", Array(l.prefix(c)), 0, open < 720 ? open : 660, 720) { out.append(x) }
            if let x = block(d, "오후", Array(l.dropFirst(c)), c, 780, 1080) { out.append(x) }
        }
        return out
    }
    private func block(_ d: String, _ h: String, _ part: [Stop], _ from: Int, _ a: Double, _ b: Double) -> CalItem? {
        guard !part.isEmpty, let s = vegas(d, a), let t = vegas(d, b) else { return nil }
        var order: [String] = [], n: [String: Int] = [:], lines: [String] = []
        for (i, x) in part.enumerated() {
            let e = ex(x.n)
            if n[e.zone] == nil { order.append(e.zone) }
            n[e.zone, default: 0] += 1
            lines.append("\(from + i + 1). \(e.name) (\(place(e)))")
        }
        let names: [String] = order.map { z in (zoneNames[z] ?? "기타").replacingOccurrences(of: "LVCC ", with: "") + " \(n[z] ?? 0)곳" }
        let title = "CES " + h + " · " + names.prefix(3).joined(separator: ", ") + (names.count > 3 ? " 외" : "")
        return CalItem(id: d + h, title: title, place: zoneNames[order[0]] ?? "", notes: String(lines.joined(separator: "\n").prefix(6000)), start: s, end: t, free: true)
    }
    private func vegas(_ d: String, _ m: Double) -> Date? {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "America/Los_Angeles") ?? .current
        return c.date(from: DateComponents(year: 2027, month: 1, day: Int(d.dropFirst()), hour: Int(m) / 60, minute: Int(m) % 60))
    }
    let walk = Walker()
    private func dayInfo(_ d: String) -> [String: Any] { route.t[d] as? [String: Any] ?? [:] }
    /// 오전·오후에 쓸 수 있는 시간(분). 미팅 시간은 뺌
    private func caps(_ d: String, _ evs: [Ev]) -> (a: Double, p: Double, s: Double) {
        let s = minutes(dayInfo(d)["s"] as? String ?? (d == "d7" ? "09:00" : "10:00"))
        func busy(_ lo: Double, _ hi: Double) -> Double {
            var n = 0.0
            for e in evs { n += max(0, min(hi, minutes(e.e)) - max(lo, minutes(e.s))) }
            return n
        }
        return (max(30, 720 - s - busy(s, 720)), max(60, 300 - busy(780, 1080)), s)
    }
    /// 앞에서 몇 곳까지가 오전인지
    func cut(_ d: String, _ r: RouteState) -> Int {
        let l = r.days[d] ?? [], x = r.t[d] as? [String: Any] ?? [:]
        if let id = x["pm"] as? String {
            if id.isEmpty { return l.count }
            return l.firstIndex { $0.id == id } ?? min((x["cut"] as? NSNumber)?.intValue ?? l.count, l.count)
        }
        let c = caps(d, [])
        return Int((Double(l.count) * c.a / (c.a + c.p)).rounded())
    }
    private func setCut(_ d: String, _ n: Int) {
        let l = route.days[d] ?? []
        var x = dayInfo(d)
        if l.isEmpty { for k in ["pm", "cut", "pin", "from"] { x.removeValue(forKey: k) } } else { x["pm"] = n < l.count ? l[n].id : ""; x["cut"] = n }
        route.t[d] = x
    }
    private func halfPins(_ d: String) -> [String: String] { dayInfo(d)["pin"] as? [String: String] ?? [:] }
    private func note(_ d: String, pin: [String: String], from: String?) {
        var x = dayInfo(d)
        x["pin"] = pin
        if let from { x["from"] = from } else { x.removeValue(forKey: "from") }
        route.t[d] = x
    }
    /// 담은 곳이 오전 a인지 오후 p인지
    func halfOf(_ id: String) -> String? {
        guard let d = dayOf(id), d != "pool", let i = route.days[d]?.firstIndex(where: { $0.id == id }) else { return nil }
        return i < cut(d, route) ? "a" : "p"
    }
    private func startID(_ d: String) -> String? { dayInfo(d)["from"] as? String }
    /// 미팅은 그 전시장을 도는 사이에, 시간이 늦을수록 뒤에 끼움
    func timeline(_ d: String) -> [TimelineRow] {
        let l = route.days[d] ?? [], c = cut(d, route)
        var at: [Int: [Ev]] = [:], low = 0
        for e in events(d) {
            let s = minutes(e.s), am = s < 720, lo = am ? 0 : c, hi = am ? c : l.count
            let part = am ? (s - 540) / 180 : (s - 780) / 300
            var i = lo + Int((Double(hi - lo) * min(1, max(0, part))).rounded())
            let same = (lo..<hi).filter { ex(l[$0].n).zone == e.z }
            if let a = same.first, let b = same.last { i = min(max(i, a), b + 1) }
            i = min(max(i, low), l.count); low = i
            at[i, default: []].append(e)
        }
        var rows: [TimelineRow] = []
        for i in 0...l.count {
            for e in at[i] ?? [] { rows.append(TimelineRow(id: e.id, zone: e.z, kind: .event(title: e.title, start: e.s, end: e.e, place: e.place, meeting: e.m), half: minutes(e.s) < 720 ? "a" : "p")) }
            if i < l.count { let e = ex(l[i].n); rows.append(TimelineRow(id: l[i].id, zone: e.zone, kind: .stop(i, l[i], e), half: i < c ? "a" : "p")) }
        }
        return rows
    }
    /// 여기를 첫 번째로 놓고 남은 순서를 다시 짬
    func startFrom(_ d: String, _ id: String) {
        let old = route
        var pin = halfPins(d); pin[id] = nil
        note(d, pin: pin, from: id)
        optimize(d); saveRoute(); say("\(ex(id).name)부터 도는 순서입니다", undo: back(old))
    }
    /// 이 전시장부터 돌기. 안에서는 덜 걷는 곳부터
    func startZone(_ d: String, _ z: String) {
        let old = route
        note(d, pin: halfPins(d).filter { ex($0.key).zone != z }, from: "z:" + z)
        optimize(d); saveRoute(); say("\(zoneNames[z] ?? "기타")부터 도는 순서입니다", undo: back(old))
    }
    /// 직접 고른 출발점인지
    func pickedStart(_ d: String) -> Bool {
        guard let f = startID(d) else { return false }
        return f.hasPrefix("z:") || (route.days[d] ?? []).contains { $0.id == f && !isSeen(f) }
    }
    /// 두 곳 사이가 얼마나 먼지. 전시장이 다르면 훨씬 멀게
    private func apart(_ a: Stop?, _ b: Stop?) -> Double {
        guard let a, let b else { return 0 }
        let x = ex(a.n), y = ex(b.n)
        if x.zone != y.zone { return moveTime(x.zone, y.zone) * 1000 }
        guard let p = loc(x), let q = loc(y), p.hall == q.hall else { return 500 }
        return Double(hypot(p.c.x - q.c.x, p.c.y - q.c.y))
    }
    /// 오전·오후 직접 바꾸기. 옮긴 곳만 가까운 자리에 끼우고 나머지 순서는 그대로
    func setHalf(_ d: String, _ ids: [String], _ h: String) {
        let old = route
        var pin = halfPins(d)
        for i in ids { pin[i] = h }
        let from = startID(d)
        note(d, pin: pin, from: from.flatMap { h == "p" && ids.contains($0) ? nil : $0 })
        var l = route.days[d] ?? [], c = cut(d, old)
        for id in ids {
            guard let i = l.firstIndex(where: { $0.id == id }), (i < c) != (h == "a") else { continue }
            let x = l.remove(at: i)
            if i < c { c -= 1 }
            let went = l.prefix { isSeen($0.id) }.count
            let lo = h == "a" ? min(c, max(went, c > 0 ? 1 : 0)) : max(c, min(went, l.count)), hi = h == "a" ? c : l.count
            var at = hi, low = Double.infinity
            for k in lo...max(lo, hi) {
                let u = k > 0 ? l[k - 1] : nil, v = k < l.count ? l[k] : nil
                let add = apart(u, x) + apart(x, v) - apart(u, v)
                if add < low { low = add; at = k }
            }
            l.insert(x, at: at)
            if h == "a" { c += 1 }
        }
        route.days[d] = l; setCut(d, c); saveRoute()
        say("\(ids.count)곳을 \(h == "a" ? "오전" : "오후")으로 옮겼습니다".replacingOccurrences(of: "오후으로", with: "오후로"), undo: back(old))
    }
    /// 출장 당일이면 라스베이거스 지금 시각(분)
    private func clock(_ d: String) -> Double? {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "America/Los_Angeles") ?? .current
        let p = c.dateComponents([.year, .month, .day, .hour, .minute], from: Date())
        guard p.year == 2027, p.month == 1, "d\(p.day ?? 0)" == d else { return nil }
        return Double((p.hour ?? 0) * 60 + (p.minute ?? 0))
    }
    /// 미팅에 맞춰 전시장 순서와 오전·오후를 정하고, 홀 안에서는 통로로 덜 걷는 순서
    private func optimize(_ d: String) {
        guard let list = route.days[d], !list.isEmpty else { setCut(d, 0); return }
        let pin = halfPins(d), from = startID(d), evs = events(d), cap = caps(d, evs), c0 = cut(d, route)
        let done = list.filter { isSeen($0.id) }, todo = list.filter { !isSeen($0.id) }
        let doneAM = list.prefix(c0).filter { isSeen($0.id) }.count
        /// 이미 오후면 남은 곳은 전부 오후
        let late = doneAM < done.count || (clock(d) ?? 0) >= 720
        let start = todo.first { $0.id == from }, last = done.max { (seen[$0.id] ?? 0) < (seen[$1.id] ?? 0) }
        var by: [String: [Stop]] = [:]
        for s in todo { by[ex(s.n).zone, default: []].append(s) }
        let zones = zoneSeq.filter { by[$0] != nil }
        var first: String?
        let fz = from.flatMap { $0.hasPrefix("z:") ? String($0.dropFirst(2)) : nil }
        if let z = fz, by[z] != nil, !done.contains(where: { ex($0.n).zone == z }) { first = z }
        else if let s = start ?? last { let z = ex(s.n).zone; if by[z] != nil { first = z } }
        let head = first.map { [$0] } ?? [], rest = zones.filter { $0 != first }
        func perms(_ a: [String]) -> [[String]] {
            a.count <= 1 ? [a] : a.indices.flatMap { i in var r = a; let x = r.remove(at: i); return perms(r).map { [x] + $0 } }
        }
        let n = todo.count, goal = cap.a / (cap.a + cap.p)
        let origin = start.map { ex($0.n).zone } ?? last.map { ex($0.n).zone } ?? "HO"
        let ev = evs.map { (z: $0.z, s: minutes($0.s)) }
        /// 이동이 적고, 미팅 있는 전시장이 그 시간대에 있고, 오전·오후가 고를수록 좋음. 머무는 시간은 안 봄
        func score(_ o: [String], _ k: Int) -> Double {
            var v = 0.0, z = origin, i = 0, split = false
            var am: [String] = [], pm: [String] = []
            for zone in o {
                let m = by[zone]?.count ?? 0
                if zone != z { v += moveTime(z, zone) }
                z = zone
                if i < k { am.append(zone) }
                if i + m > k { pm.append(zone) }
                if i < k && i + m > k { split = true }
                i += m
            }
            for e in ev {
                let side = e.s < 720 ? am : pm
                let part = min(1, max(0, e.s < 720 ? (e.s - 540) / 180 : (e.s - 780) / 300))
                if let p = side.firstIndex(of: e.z) { v += abs((Double(p) + 0.5) / Double(side.count) - part) * 10 }
                else { v += 2 * (side.map { moveTime($0, e.z) }.min() ?? 10) }
            }
            if !late {
                v += abs(Double(k) / Double(max(n, 1)) - goal) * 40
                if k == 0 && n > 2 { v += 60 }
                if split { v += 4 }
            }
            return v
        }
        var best = head + rest, half = 0, low = Double.infinity
        for r in rest.count > 6 ? [rest] : perms(rest) {
            let o = head + r
            var ks = [0], sum = 0
            if !late {
                for z in o { sum += by[z]?.count ?? 0; ks.append(sum) }
                ks.append(Int((Double(n) * cap.a / (cap.a + cap.p)).rounded()))
            }
            for k in ks { let v = score(o, k); if v < low - 0.01 { low = v; best = o; half = k } }
        }
        let seq = venues.flatMap(\.halls)
        var here = last, lead = start
        /// 전시장 순서대로, 홀마다 걷는 순서로
        func lay(_ g: [Stop]) -> [Stop] {
            var out: [Stop] = []
            for z in best {
                let a = g.filter { ex($0.n).zone == z }
                var halls: [String: [(Stop, Loc)]] = [:]
                for s in a { if let l = loc(ex(s.n)) { halls[l.hall, default: []].append((s, l)) } }
                let now = (lead ?? here).flatMap { loc(ex($0.n))?.hall }
                func rank(_ h: String) -> Int { h == now ? -1 : seq.firstIndex(of: h) ?? 99 }
                for h in halls.keys.sorted().sorted(by: { rank($0) < rank($1) }) {
                    guard let H = data.halls[h], let items = halls[h] else { continue }
                    var ix = items.map { $0.1.index }
                    let put: [Int]
                    if let o = lead, let i = items.firstIndex(where: { $0.0.id == o.id }) {
                        put = walk.order(H, ix, start: i)
                    } else if let p = here.flatMap({ loc(ex($0.n)) }), p.hall == h {
                        ix.insert(p.index, at: 0)
                        put = walk.order(H, ix, start: 0).filter { $0 > 0 }.map { $0 - 1 }
                    } else { put = walk.order(H, ix) }
                    let got = put.map { items[$0].0 }
                    if let o = lead, got.contains(where: { $0.id == o.id }) { lead = nil }
                    out += got; here = got.last ?? here
                }
                out += a.filter { loc(ex($0.n)) == nil }
            }
            return out
        }
        let whole = lay(todo)
        var am = Set(whole.prefix(half).map(\.id))
        if !late {
            for (i, h) in pin { if h == "a" { am.insert(i) } else { am.remove(i) } }
            if let s = start, !am.isEmpty { am.insert(s.id) }
        }
        here = last; lead = start
        let a = lay(todo.filter { am.contains($0.id) }), p = lay(todo.filter { !am.contains($0.id) })
        route.days[d] = done + a + p
        setCut(d, late ? doneAM : done.count + a.count)
    }
    /// 팀 리스트에서 아직 안 담은 곳. g가 비면 전체
    func listed(_ k: String, _ g: String) -> [String] { data.ex.filter { onList(k, $0) && (g.isEmpty || info($0)[k] == g) && dayOf($0.id) == nil }.map(\.id) }
}
