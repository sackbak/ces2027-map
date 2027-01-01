import SwiftUI

func norm(_ s: String) -> String {
    String(s.lowercased().unicodeScalars.filter { c in
        let v = c.value
        return (v >= 97 && v <= 122) || (v >= 48 && v <= 57) || (v >= 0xAC00 && v <= 0xD7A3)
    }.map(Character.init))
}
func minutes(_ s: String) -> Double {
    let p = s.split(separator: ":").compactMap { Double($0) }
    return p.count == 2 ? p[0] * 60 + p[1] : 0
}
func nowMS() -> Double { (Date().timeIntervalSince1970 * 1000).rounded() }

struct Exhibitor: Identifiable, Hashable {
    let id: String
    let name, country, area, booth, tags, cats, intro: String
    let zone: String
    let key: String
}
struct Stop: Identifiable, Hashable {
    var n: String
    var dur: Double
    var id: String { norm(n) }
}
struct Meeting: Identifiable, Hashable {
    var id = "m" + String(Int(nowMS()))
    var n = "", title = "", d = "d6", s = "14:00", e = "15:00", place = "", who = "", memo = ""
    /// 우리 팀 중 누가 가는지. 비어 있으면 모두
    var att: [String] = []
    init() {}
    init?(_ j: [String: Any]) {
        guard let i = j["id"] as? String else { return nil }
        id = i
        func g(_ k: String) -> String { j[k] as? String ?? "" }
        n = g("n"); title = g("title"); d = g("d"); s = g("s"); e = g("e"); place = g("place"); who = g("who"); memo = g("memo"); att = j["att"] as? [String] ?? []
    }
    var json: [String: Any] { ["id": id, "n": n, "title": title, "d": d, "s": s, "e": e, "place": place, "who": who, "memo": memo, "att": att] }
}
struct RouteState {
    var days: [String: [Stop]] = ["d5": [], "d6": [], "d7": []]
    var pool: [Stop] = []
    var ev: [[String: Any]] = []
    var t: [String: Any] = [:]
    init() {}
    init(_ j: [String: Any]) {
        func stops(_ a: Any?) -> [Stop] {
            (a as? [[String: Any]] ?? []).compactMap { x in
                guard let n = x["n"] as? String else { return nil }
                return Stop(n: n, dur: (x["dur"] as? NSNumber)?.doubleValue ?? 15)
            }
        }
        let ds = j["days"] as? [String: Any] ?? [:]
        for d in ["d5", "d6", "d7"] { days[d] = stops(ds[d]) }
        pool = stops(j["pool"])
        ev = j["ev"] as? [[String: Any]] ?? []
        t = j["t"] as? [String: Any] ?? [:]
    }
    var json: [String: Any] {
        func a(_ s: [Stop]) -> [[String: Any]] { s.map { ["n": $0.n, "dur": $0.dur] } }
        return ["days": days.mapValues(a), "pool": a(pool), "ev": ev, "t": t]
    }
    var all: [Stop] { (days["d5"] ?? []) + (days["d6"] ?? []) + (days["d7"] ?? []) + pool }
    var count: Int { all.count }
}
struct TimelineRow: Identifiable {
    enum Kind { case stop(Int, Stop, Exhibitor), event(title: String, start: String, end: String, place: String, meeting: Meeting?) }
    let id: String
    let zone: String
    let kind: Kind
    /// 오전 a, 오후 p
    var half = "a"
}
/// 내가 이름 붙여 만든 리스트. 날짜 동선과는 따로
struct MyList: Identifiable, Hashable {
    var id: String
    var name: String
    var ids: [String] = []
    init(id: String, name: String, ids: [String] = []) { self.id = id; self.name = name; self.ids = ids }
    init?(_ j: [String: Any]) {
        guard let i = j["id"] as? String, let n = j["name"] as? String else { return nil }
        id = i; name = n; ids = j["ids"] as? [String] ?? []
    }
    var json: [String: Any] { ["id": id, "name": name, "ids": ids] }
}
/// 리스트 이름을 묻는 창. edit가 있으면 이름 바꾸기, 없으면 ids를 담아 새로 만들기
struct ListAsk: Equatable { var ids: [String] = []; var edit: String?; var open = false }
struct RouteSnapshot: Identifiable { let id: Double; let state: RouteState }
struct ListChange: Identifiable { let id: String; let list, name, by: String; let add: Bool; let ts: Double; var grade = "" }

struct Booth { let label: String; let ex: Int; let path: Path; let rect: CGRect }
struct Hall {
    let id, name: String; let booths: [Booth]
    /// 화면에 꽉 채울 범위 (건물 외곽선까지)
    let rect: CGRect
    let floor, taken, empty: Path
    let icons: [(String, CGPoint)], doors: [(String, CGPoint)]
    init(_ id: String, _ booths: [Booth], _ plan: [String: Any] = [:]) {
        self.id = id; name = hallNames[id] ?? id; self.booths = booths
        var f = Path(), t = Path(), e = Path()
        for ring in plan["o"] as? [[NSNumber]] ?? [] { f.addPath(ringPath(ring)) }
        let all = booths.map(\.rect).reduce(CGRect.null) { $0.union($1) }
        if f.isEmpty { f = Path(roundedRect: all.insetBy(dx: -40, dy: -40), cornerRadius: 24) }
        for b in booths { if b.ex >= 0 { t.addPath(b.path) } else { e.addPath(b.path) } }
        floor = f; taken = t; empty = e; rect = f.boundingRect.union(all)
        func marks(_ k: String) -> [(String, CGPoint)] {
            (plan[k] as? [[Any]] ?? []).compactMap { a in
                guard a.count > 2, let n = a[0] as? String, let x = a[1] as? NSNumber, let y = a[2] as? NSNumber else { return nil }
                return (n, CGPoint(x: x.doubleValue, y: y.doubleValue))
            }
        }
        icons = marks("i"); doors = marks("d")
    }
}
func ringPath(_ p: [NSNumber]) -> Path {
    var o = Path()
    for k in stride(from: 0, to: p.count - 1, by: 2) {
        let q = CGPoint(x: p[k].doubleValue, y: p[k + 1].doubleValue)
        if k == 0 { o.move(to: q) } else { o.addLine(to: q) }
    }
    o.closeSubpath(); return o
}
struct Loc: Hashable { let hall: String; let index: Int; let rect: CGRect; var c: CGPoint { CGPoint(x: rect.midX, y: rect.midY) } }

let dayKeys = ["d5", "d6", "d7"]
/// 전시장이 여는 날만 (1/4, 1/5는 미디어데이)
let boothDays = ["d6", "d7"]
let allDays = ["d4", "d5", "d6", "d7"]
func dayLabel(_ d: String) -> String { ["d4": "1/4", "d5": "1/5", "d6": "1/6", "d7": "1/7", "pool": "미정"][d] ?? "" }
func dayWeek(_ d: String) -> String { ["d4": "월", "d5": "화", "d6": "수", "d7": "목"][d] ?? "" }
func dayColor(_ d: String) -> Color { d.hasPrefix("L:") ? .blue : ["d5": .purple, "d6": .blue, "d7": .orange, "mtg": .pink][d] ?? .gray }
let zoneNames = ["LW": "LVCC 웨스트홀", "LC": "LVCC 센트럴홀", "LN": "LVCC 노스홀", "LS": "LVCC 사우스홀", "VE": "베네시안", "FO": "퐁텐블로", "AR": "ARIA·코스모", "WY": "윈·앙코르", "WG": "웨스트게이트", "RW": "리조트월드", "MB": "만달레이베이", "X": "기타"]
let zoneSeq = ["LW", "LN", "LC", "LS", "VE", "FO", "WG", "WY", "RW", "AR", "MB", "X"]
let fieldOrder = ["AI·클라우드", "반도체", "국내 대기업", "모빌리티·자율주행", "산업·자율화", "전자·가전", "유통·커머스·화주"]
let countryKR = ["United States": "미국", "China": "중국", "South Korea": "한국", "Taiwan": "대만", "France": "프랑스", "Hong Kong SAR": "홍콩", "Japan": "일본", "Canada": "캐나다", "Turkey": "튀르키예", "Germany": "독일", "Netherlands": "네덜란드", "Singapore": "싱가포르", "United Kingdom": "영국", "Switzerland": "스위스", "Belgium": "벨기에", "Israel": "이스라엘", "India": "인도", "Australia": "호주", "Austria": "오스트리아", "Poland": "폴란드"]

func zoneOf(_ area: String) -> String {
    let a = area.lowercased()
    func h(_ s: String) -> Bool { a.contains(s) }
    if h("west hall") || h("diamond") { return "LW" }
    if h("central") || h("grand lobby") { return "LC" }
    if h("north") { return "LN" }
    if h("south") || h("silver") { return "LS" }
    if a.hasPrefix("lvcc") { return "LC" }
    if h("venetian") { return "VE" }
    if h("fontainebleau") { return "FO" }
    if h("aria") || h("vdara") || h("cosmopolitan") || h("bellagio") { return "AR" }
    if h("wynn") || h("encore") { return "WY" }
    if h("westgate") { return "WG" }
    if h("resorts world") { return "RW" }
    if h("mandalay") { return "MB" }
    return "X"
}
let hallZone: [String: String] = ["NN": "LW", "EE": "LW", "RR": "LW", "B": "LC", "L": "LC", "A": "LN", "E": "LN", "D": "LS", "C": "LS", "X": "VE", "M": "VE", "H": "VE", "Y": "VE", "J": "VE", "K": "VE", "U": "VE", "AAA": "FO", "F": "FO", "FF": "FO", "FFF": "FO", "G": "FO", "O": "FO", "PP": "WY", "QQ": "WY", "P": "WY", "N": "WG", "TT": "RW", "W": "WY"]
let moveTable: [String: [String: Double]] = [
    "LW": ["LC": 10, "LN": 12, "LS": 15, "VE": 30, "FO": 12, "WG": 15, "AR": 35, "WY": 25, "RW": 20, "MB": 30, "HO": 18],
    "LC": ["LN": 7, "LS": 8, "VE": 28, "FO": 15, "WG": 12, "AR": 35, "WY": 25, "RW": 22, "MB": 30, "HO": 15],
    "LN": ["LS": 12, "VE": 25, "FO": 15, "WG": 8, "AR": 35, "WY": 22, "RW": 22, "MB": 32, "HO": 18],
    "LS": ["VE": 30, "FO": 18, "WG": 15, "AR": 35, "WY": 25, "RW": 25, "MB": 30, "HO": 14],
    "VE": ["FO": 20, "WG": 25, "AR": 25, "WY": 12, "RW": 20, "MB": 25, "HO": 25],
    "FO": ["WG": 20, "AR": 25, "WY": 15, "RW": 12, "MB": 28, "HO": 20],
    "WG": ["AR": 30, "WY": 20, "RW": 20, "MB": 30, "HO": 15],
    "AR": ["WY": 22, "RW": 25, "MB": 15, "HO": 25],
    "WY": ["RW": 15, "MB": 28, "HO": 20], "RW": ["MB": 30, "HO": 22], "MB": ["HO": 25]]
func moveTime(_ a: String, _ b: String) -> Double {
    if a == b { return 3 }
    if a == "X" || b == "X" { return 20 }
    return moveTable[a]?[b] ?? moveTable[b]?[a] ?? 25
}

/// 방 번호가 공개 안 된 호텔 스위트. 원본이 큰 네모 하나라 업체 목록 칸으로 바꿔 그림
private let suiteHalls = ["U": "venetian palazzo", "O": "fontainebleau", "AA": "aria", "BB": "vdara", "P": "wynn encore", "ZZ": "cosmopolitan", "MM": "bellagio", "N": "westgate", "TT": "resorts world"]
private func suiteOf(_ token: String) -> String? {
    var t = token.lowercased().trimmingCharacters(in: .whitespaces)
    while let c = t.last, c.isNumber || c == " " { t.removeLast() }
    guard t.hasSuffix(" hospitality suites") else { return nil }
    let head = String(t.dropLast(" hospitality suites".count))
    return suiteHalls.first { $0.value == head }?.key
}
private func suiteCell(_ i: Int, _ n: Int) -> CGRect {
    let cols = n > 40 ? 6 : n > 12 ? 5 : 4
    return CGRect(x: Double(i % cols) * 212, y: Double(i / cols) * 92, width: 200, height: 80)
}

private func planBox(_ booths: [[Any]]) -> CGRect {
    var x0 = Double.infinity, y0 = Double.infinity, x1 = -Double.infinity, y1 = -Double.infinity
    for b in booths {
        guard b.count >= 3, let p = b[2] as? [NSNumber], p.count >= 6 else { continue }
        for k in stride(from: 0, to: p.count - 1, by: 2) {
            let x = p[k].doubleValue, y = p[k + 1].doubleValue
            x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y)
        }
    }
    return x0 <= x1 ? CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0) : .zero
}
/// 화면엔 홀 하나씩만 보이지만, 동선 순서 계산에서 홀끼리 안 섞이게 자리를 떨어뜨려 둠
private func mapLayout(_ box: [String: CGRect]) -> [String: CGPoint] {
    var out: [String: CGPoint] = [
        "NN": CGPoint(x: 0, y: 0), "EE": CGPoint(x: 0, y: 2700), "RR": CGPoint(x: 1300, y: 2700), "L": CGPoint(x: 1850, y: 1470),
        "E": CGPoint(x: 2440, y: 0), "A": CGPoint(x: 2440, y: 541), "B": CGPoint(x: 2440, y: 1470), "D": CGPoint(x: 2440, y: 2428), "C": CGPoint(x: 2440, y: 2981)]
    var y: CGFloat = 6000
    for v in venues where v.id != "LV" { for h in v.halls { if let b = box[h] { out[h] = CGPoint(x: 0, y: y); y += b.height + 400 } } }
    return out
}

struct Bundled {
    var ex: [Exhibitor] = []
    var halls: [String: Hall] = [:]
    var exNames: [String] = []
    var booths: [String: [Loc]] = [:]
    var suites: [String: Loc] = [:]

    static func load() -> Bundled {
        var o = Bundled()
        func json(_ n: String) -> [String: Any] {
            guard let u = Bundle.main.url(forResource: n, withExtension: "json"), let d = try? Data(contentsOf: u),
                  let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return [:] }
            return j
        }
        var seen = Set<String>()
        for r in json("exhibitors")["d"] as? [[Any]] ?? [] {
            func s(_ i: Int) -> String { i < r.count ? (r[i] as? String ?? "") : "" }
            let id = norm(s(0))
            if id.isEmpty || !seen.insert(id).inserted { continue }
            o.ex.append(Exhibitor(id: id, name: s(0), country: s(1), area: s(2), booth: s(3), tags: s(4), cats: s(5), intro: s(6),
                                  zone: zoneOf(s(2)), key: id + "|" + norm(s(4) + s(6)) + "|" + norm(s(3))))
        }
        let f = json("floorplan-data")
        o.exNames = (f["ex"] as? [[Any]] ?? []).map { $0.first as? String ?? "" }
        // 스위트 업체 모으기 + 평면도에 이름이 빠진 방 채우기
        var guests: [String: [Exhibitor]] = [:], owner: [String: String] = [:]
        for e in o.ex where !e.id.contains("hospitalitysuites") {
            var put = Set<String>()
            for t in e.booth.split(whereSeparator: { $0 == "," || $0 == ";" }) {
                let k = t.trimmingCharacters(in: .whitespaces)
                if let h = suiteOf(k) { if put.insert(h).inserted { guests[h, default: []].append(e) } } else if owner[k] == nil { owner[k] = e.name }
            }
        }
        let extra = json("plan")
        // 주최측이 건물 밖에 쌓아둔 칸은 진짜 부스가 아니라서 뺌
        let plans = (f["h"] as? [[String: Any]] ?? []).map { h -> [String: Any] in
            guard let id = h["id"] as? String, let rings = (extra[id] as? [String: Any])?["o"] as? [[NSNumber]], let list = h["b"] as? [[Any]] else { return h }
            var area = Path(); for r in rings { area.addPath(ringPath(r)) }
            var n = h
            n["b"] = list.filter { b in
                guard b.count >= 3, let p = b[2] as? [NSNumber], ((b[1] as? NSNumber)?.intValue ?? -1) < 0, owner[b[0] as? String ?? ""] == nil else { return true }
                let r = ringPath(p).boundingRect
                return area.contains(CGPoint(x: r.midX, y: r.midY))
            }
            return n
        }
        var raw: [String: CGRect] = [:]
        for h in plans { if let id = h["id"] as? String { raw[id] = planBox(h["b"] as? [[Any]] ?? []) } }
        for (h, g) in guests { raw[h] = g.indices.map { suiteCell($0, g.count) }.reduce(CGRect.null) { $0.union($1) } }
        let origin = mapLayout(raw)
        for h in plans {
            guard let id = h["id"] as? String else { continue }
            let dx = (origin[id]?.x ?? 0) - (raw[id]?.minX ?? 0), dy = (origin[id]?.y ?? 0) - (raw[id]?.minY ?? 0)
            var list: [Booth] = []
            if let g = guests[id] {
                for (i, e) in g.enumerated() {
                    let r = suiteCell(i, g.count).offsetBy(dx: dx, dy: dy)
                    if o.suites[e.id] == nil { o.suites[e.id] = Loc(hall: id, index: i, rect: r) }
                    list.append(Booth(label: "", ex: o.exNames.count, path: Path(r), rect: r)); o.exNames.append(e.name)
                }
                o.halls[id] = Hall(id, list)
                continue
            }
            for (i, b) in (h["b"] as? [[Any]] ?? []).enumerated() {
                guard b.count >= 3, let p = b[2] as? [NSNumber], p.count >= 6 else { continue }
                var path = Path()
                for k in stride(from: 0, to: p.count - 1, by: 2) {
                    let q = CGPoint(x: p[k].doubleValue + dx, y: p[k + 1].doubleValue + dy)
                    if k == 0 { path.move(to: q) } else { path.addLine(to: q) }
                }
                path.closeSubpath()
                let r = path.boundingRect
                let label = b[0] as? String ?? ""
                o.booths[label, default: []].append(Loc(hall: id, index: list.count, rect: r))
                var who = (b[1] as? NSNumber)?.intValue ?? -1
                if who < 0, let n = owner[label] { who = o.exNames.count; o.exNames.append(n) }
                list.append(Booth(label: label, ex: who, path: path, rect: r))
                _ = i
            }
            func move(_ x: NSNumber, _ d: CGFloat) -> NSNumber { NSNumber(value: x.doubleValue + Double(d)) }
            var p = extra[id] as? [String: Any] ?? [:]
            let rings = p["o"] as? [[NSNumber]] ?? []
            p["o"] = rings.map { r -> [NSNumber] in r.enumerated().map { move($0.element, $0.offset % 2 == 0 ? dx : dy) } }
            for k in ["i", "d"] {
                let rows = p[k] as? [[Any]] ?? []
                p[k] = rows.map { a -> [Any] in a.count > 2 ? [a[0], move(a[1] as? NSNumber ?? 0, dx), move(a[2] as? NSNumber ?? 0, dy)] : a }
            }
            o.halls[id] = Hall(id, list, p)
        }
        return o
    }
}
