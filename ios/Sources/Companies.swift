import SwiftUI

enum Filter: Hashable {
    case all, mine, strategy, invest, tes, tech, unseen, country(String), zone(String), tag(String), field(String)
    var label: String {
        switch self {
        case .all: "전체"; case .mine: "내 동선"; case .strategy: "전략"; case .invest: "투자"; case .tes: "TES"; case .tech: "빅테크"; case .unseen: "미방문"
        case .country(let c): countryKR[c] ?? c
        case .zone(let z): zoneNames[z] ?? z
        case .tag(let t): t
        case .field(let f): f
        }
    }
}

struct CompanyList: View {
    @EnvironmentObject var store: Store
    let title: String
    let big: Bool
    var initial: Filter = .all
    /// 윗줄에서 연 종류, 종류마다 고른 것
    @State var shown: String?
    @State var on: [String: Set<String>] = [:]
    /// 전략·투자 안에서 상·중·하
    @State var level = ""
    @State var query = ""
    @State var selecting = false
    @State var picked = Set<String>()
    @State var detail: Exhibitor?
    @State var pasting = false

    private static let allGroups: [(String, [String])] = [
        ("장소", ["센트럴홀", "노스홀", "사우스홀", "웨스트홀", "베네시안", "그 외"]),
        ("국가", ["한국", "미국", "중국", "일본", "대만", "프랑스", "그 외"]),
        ("규모", ["빅테크", "국내 대기업", "스타트업", "미분류"]),
        ("사업", ["전략", "투자", "TES", "전략·투자 공통"]),
        ("분야", ["로보틱스", "물류", "AI반도체", "혁신상"]),
        ("내 동선", ["담은 곳", "안 담은 곳", "미방문", "방문완료", "메모한 곳"])]
    private static let halls = ["센트럴홀": "LC", "노스홀": "LN", "사우스홀": "LS", "웨스트홀": "LW", "베네시안": "VE"]
    private static let nations = ["한국": "South Korea", "미국": "United States", "중국": "China", "일본": "Japan", "대만": "Taiwan", "프랑스": "France"]
    private var groups: [(String, [String])] {
        Self.allGroups.filter { g in
            if big && g.0 == "규모" { return false }
            switch initial {
            case .zone: return g.0 != "장소"
            case .country: return g.0 != "국가"
            case .strategy, .invest, .tes: return g.0 != "사업"
            default: return true
            }
        }
    }
    private var any: Bool { on.values.contains { !$0.isEmpty } }
    private var fillKey: String? {
        if initial == .strategy { return "s" }
        if initial == .invest { return "i" }
        if initial == .tes { return "t" }
        let v = on["사업"] ?? []
        return v == ["전략"] ? "s" : v == ["투자"] ? "i" : v == ["TES"] ? "t" : nil
    }
    private func levelText(_ g: String) -> String {
        guard let k = fillKey else { return g }
        let n = store.data.ex.filter { store.onList(k, $0) && (g.isEmpty || store.info($0)[k] == g) && match($0) && fits($0, "사업") }.count
        return "\(g.isEmpty ? "전체" : g) \(n)"
    }
    private func match(_ e: Exhibitor) -> Bool {
        switch initial {
        case .all: true
        case .mine: store.dayOf(e.id) != nil
        case .strategy: store.onList("s", e)
        case .invest: store.onList("i", e)
        case .tes: store.onList("t", e)
        case .tech: store.info(e)["f"] != nil
        case .unseen: !store.isSeen(e.id)
        case .country(let c): e.country == c
        case .zone(let z): e.zone == z
        case .tag(let t): e.tags.contains(t)
        case .field(let f): store.info(e)["f"] == f
        }
    }
    private func has(_ g: String, _ o: String, _ e: Exhibitor) -> Bool {
        switch g {
        case "장소":
            if let z = Self.halls[o] { return e.zone == z }
            return !Self.halls.values.contains(e.zone)
        case "국가":
            if let c = Self.nations[o] { return e.country == c }
            return !Self.nations.values.contains(e.country)
        case "규모":
            let f = store.info(e)["f"], young = e.cats.contains("Startups")
            switch o {
            case "빅테크": return f != nil && f != "국내 대기업"
            case "국내 대기업": return f == "국내 대기업"
            case "스타트업": return young
            default: return f == nil && !young
            }
        case "사업":
            if o == "전략·투자 공통" { return store.onList("s", e) && store.onList("i", e) }
            return store.onList(o == "전략" ? "s" : o == "투자" ? "i" : "t", e)
        case "분야": return e.tags.contains(o)
        default:
            switch o {
            case "담은 곳": return store.dayOf(e.id) != nil
            case "안 담은 곳": return store.dayOf(e.id) == nil
            case "미방문": return !store.isSeen(e.id)
            case "메모한 곳": return store.notes[e.id] != nil
            default: return store.isSeen(e.id)
            }
        }
    }
    /// 종류끼리는 모두, 한 종류 안에서는 하나라도 맞으면. skip은 따지지 않을 종류
    private func fits(_ e: Exhibitor, _ skip: String = "") -> Bool {
        for (g, s) in on where g != skip && !s.isEmpty {
            if !s.contains(where: { has(g, $0, e) }) { return false }
        }
        return true
    }
    private func chip(_ t: String, _ sel: Bool, _ top: Bool) -> some View {
        let back: Color = sel ? .blue : top ? Color(uiColor: .secondarySystemGroupedBackground) : Color(uiColor: .tertiarySystemFill)
        return Text(t).font(.subheadline.weight(.medium)).lineLimit(1).fixedSize().padding(.horizontal, 13).padding(.vertical, 7)
            .foregroundStyle(sel ? Color.white : Color.primary).background(back, in: Capsule()).contentShape(Capsule())
    }
    private func topChip(_ g: String) -> some View {
        let s = on[g] ?? [], name = s.count == 1 ? (s.first ?? g) : s.isEmpty ? g : "\(g) \(s.count)"
        return Button { withAnimation(.snappy) { shown = shown == g ? nil : g } } label: { chip(name + (shown == g ? " ▴" : " ▾"), !s.isEmpty, true) }
            .accessibilityIdentifier("group." + g)
    }
    private func subRow(_ g: String, _ opts: [String]) -> some View {
        let pool = store.data.ex.filter { match($0) && (!big || store.info($0)["f"] != nil) && fits($0, g) }
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(opts, id: \.self) { o in
                    let sel = on[g]?.contains(o) == true, n = pool.filter { has(g, o, $0) }.count
                    Button { flip(g, o) } label: { chip("\(o) \(n)", sel, false) }.accessibilityIdentifier("opt." + o)
                }
            }
        }.scrollClipDisabled()
    }
    private func flip(_ g: String, _ o: String) {
        var s = on[g] ?? []
        if s.remove(o) == nil { s.insert(o) }
        on[g] = s
        if g == "사업" { level = "" }
    }
    private var filterRows: some View {
        VStack(alignment: .leading, spacing: 9) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    if any {
                        Button { on = [:]; level = "" } label: { Image(systemName: "xmark").font(.footnote.weight(.bold)).foregroundStyle(.secondary).frame(width: 34, height: 34).background(Color(uiColor: .tertiarySystemFill), in: Circle()) }
                            .accessibilityLabel("필터 지우기").accessibilityIdentifier("filter.clear")
                    }
                    ForEach(groups, id: \.0) { g in topChip(g.0) }
                }
            }.scrollClipDisabled()
            if let o = shown, let g = groups.first(where: { $0.0 == o }) {
                subRow(o, g.1)
                let others = on.filter { $0.key != o }.flatMap { $0.value }.sorted()
                if !others.isEmpty { Text("\(others.joined(separator: ", ")) 안에서 센 숫자입니다").font(.caption).foregroundStyle(.secondary).lineLimit(1) }
            }
        }.buttonStyle(.plain)
    }
    private var items: [Exhibitor] {
        let q = norm(query)
        var hits: [(e: Exhibitor, r: Int)] = []
        for e in store.data.ex {
            if big && store.info(e)["f"] == nil { continue }
            if !q.isEmpty && !e.key.contains(q) { continue }
            if let k = fillKey, !level.isEmpty, store.info(e)[k] != level { continue }
            if match(e) && fits(e) { hits.append((e: e, r: store.rank(e))) }
        }
        hits.sort { a, b in
            if a.r != b.r { return a.r < b.r }
            return a.e.name.localizedCaseInsensitiveCompare(b.e.name) == .orderedAscending
        }
        return hits.map { $0.e }
    }
    var body: some View {
        let list = items
        List {
            Section { filterRows.listRowInsets(EdgeInsets()).listRowBackground(Color.clear) }
            if fillKey != nil, store.ready {
                Section {
                    VStack(spacing: 10) {
                        Picker("등급", selection: $level) { ForEach(["", "상", "중", "하"], id: \.self) { Text(levelText($0)).tag($0) } }.pickerStyle(.segmented)
                        if !selecting { AllBar(ids: list.map(\.id)) }
                    }
                }.listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            }
            if fillKey == nil && any && !selecting && !list.isEmpty && list.count <= 300 { Section { AllBar(ids: list.map(\.id)) }.listRowInsets(EdgeInsets()).listRowBackground(Color.clear) }
            if big {
                ForEach(fieldOrder, id: \.self) { f in
                    let g = list.filter { store.info($0)["f"] == f }
                    if !g.isEmpty { Section("\(f) \(g.count)") { ForEach(g) { row($0) } } }
                }
            } else { Section { ForEach(list) { row($0) } } header: { if fillKey == nil { Text("\(list.count)곳") } } }
        }
        .listSectionSpacing(.compact)
        .overlay { if store.ready && list.isEmpty { ContentUnavailableView("조건에 맞는 기업 없음", systemImage: "magnifyingglass") } else if !store.ready { ProgressView() } }
        .navigationTitle(selecting ? (picked.isEmpty ? "항목 선택" : "\(picked.count)곳 선택") : title)
        .navigationBarBackButtonHidden(selecting)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "기업, 분야, 부스")
        .autocorrectionDisabled()
        .toolbar {
            if selecting { ToolbarItem(placement: .topBarLeading) { SelectAll(picked: $picked, visible: list.map(\.id)) } }
            if initial == .all && !big && !selecting { ToolbarItem(placement: .topBarLeading) { Button { pasting = true } label: { Image(systemName: "doc.on.clipboard") }.accessibilityLabel("목록 붙여넣기").accessibilityIdentifier("paste") } }
            ToolbarItem(placement: .topBarTrailing) { Button(selecting ? "완료" : "선택") { withAnimation { selecting.toggle() }; picked = [] } } }
        .safeAreaInset(edge: .bottom) { if selecting { BulkBar(picked: $picked, selecting: $selecting, visible: list.map(\.id), list: fillKey) } }
        .sheet(isPresented: $pasting) { PasteView() }
        .navigationDestination(item: $detail) { CompanyDetail(e: $0) }
    }
    private func row(_ e: Exhibitor) -> some View {
        let t = store.info(e), d = store.dayOf(e.id)
        return HStack(spacing: 12) {
            if selecting { Check(on: picked.contains(e.id)) }
            else if let k = fillKey { GradeMenu(k: k, e: e) }
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) { Text(e.name).font(.body).lineLimit(1); NoteMark(id: e.id) }
                HStack(spacing: 5) { PriorityTags(e: e, skip: selecting ? "" : fillKey ?? ""); MateTags(id: e.id); Text(store.place(e)).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                if big, let p = t["pt"], !p.isEmpty { Text(p).font(.caption).foregroundStyle(.primary.opacity(0.75)).lineLimit(2) }
            }
            Spacer(minLength: 4)
            if selecting { if let d { Text(dayLabel(d)).font(.subheadline.weight(.semibold)).foregroundStyle(dayColor(d)) } }
            else { DayMenu(e: e) }
        }
        .contentShape(Rectangle())
        .onTapGesture { if selecting { if picked.remove(e.id) == nil { picked.insert(e.id) } } else { detail = e } }
        .contextMenu { if !selecting { Button("여러 개 선택") { withAnimation { selecting = true }; picked = [e.id] } } }
    }
}

struct DayMenu: View {
    @EnvironmentObject var store: Store
    let e: Exhibitor
    var body: some View {
        let d = store.dayOf(e.id)
        Menu {
            ForEach(boothDays + ["pool"], id: \.self) { k in Button { store.assign([e.id], to: k) } label: { if d == k { Label(dayLabel(k), systemImage: "checkmark") } else { Text(dayLabel(k)) } } }
            if d != nil { Button(store.isSeen(e.id) ? "방문완료 취소" : "방문완료") { store.toggleSeen(e.id) }; Button("동선에서 빼기", role: .destructive) { store.assign([e.id], to: nil) } }
            Section("내 리스트") { ListItems(ids: [e.id]) }
        } label: {
            HStack(spacing: 4) { if store.isSeen(e.id) { Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(.green) }; Text(d.map(dayLabel) ?? "담기") }.font(.subheadline.weight(.semibold)).foregroundStyle(d.map(dayColor) ?? .blue)
                .padding(.horizontal, 13).padding(.vertical, 6).background(Color(.tertiarySystemFill), in: Capsule()).fixedSize()
        }
    }
}

struct CompanyDetail: View {
    @EnvironmentObject var store: Store
    let e: Exhibitor
    var mapLink = true
    @State var meeting: Meeting?
    var body: some View {
        let t = store.info(e), d = store.dayOf(e.id)
        return List {
                Section {
                    HStack { PriorityTags(e: e); Text(countryKR[e.country] ?? e.country).foregroundStyle(.secondary) }
                    LabeledContent("구역", value: store.area(e))
                    LabeledContent("부스") { Text(e.booth.isEmpty ? "미정" : e.booth).multilineTextAlignment(.trailing) }
                    if mapLink && store.loc(e) != nil { NavigationLink { MapScreen(go: MapGo(id: e.id)) } label: { Label("지도에서 보기", systemImage: "map") }.accessibilityIdentifier("tomap") }
                }
                Section { NoteField(id: e.id) } header: { Text("메모") } footer: { Text("이 기기에만 저장되며 팀원에게 보이지 않습니다.") }
                Section("내 동선") {
                    ForEach(boothDays + ["pool"], id: \.self) { k in
                        Button { store.assign([e.id], to: k) } label: { HStack { Circle().fill(dayColor(k)).frame(width: 9); Text(k == "pool" ? "날짜 미정" : "\(dayLabel(k)) (\(dayWeek(k)))").foregroundStyle(Color.primary); Spacer(); if d == k { Image(systemName: "checkmark").fontWeight(.semibold) } } }
                    }
                    if d != nil {
                        Button("동선에서 빼기", role: .destructive) { store.assign([e.id], to: nil) }
                        Button(store.isSeen(e.id) ? "방문완료 취소" : "방문완료") { store.toggleSeen(e.id) }
                    }
                }
                Section("내 리스트") {
                    ForEach(store.lists) { l in
                        Button { store.flipList(l.id, e.id) } label: { HStack { Text(l.name).foregroundStyle(Color.primary); Spacer(); if l.ids.contains(e.id) { Image(systemName: "checkmark").fontWeight(.semibold) } } }
                    }
                    Button { store.ask = ListAsk(ids: [e.id]) } label: { Label("새 리스트", systemImage: "plus") }
                }
                if !(t["pt"] ?? "").isEmpty || !(t["y"] ?? "").isEmpty {
                    Section("주목 포인트") {
                        if let p = t["pt"], !p.isEmpty { Text(p) }
                        let m = ["y", "p", "g"].compactMap { t[$0] }.filter { !$0.isEmpty }.joined(separator: " · ")
                        if !m.isEmpty { Text(m).font(.subheadline).foregroundStyle(.secondary) }
                    }
                }
                Section("우선순위 (팀 공유)") {
                    ForEach([("s", "전략"), ("i", "투자"), ("t", "TES")], id: \.0) { k, l in
                        Picker(l, selection: Binding(get: { store.gradeOf(k, e) }, set: { store.setGrade(k, [e.id], $0) })) {
                            ForEach(["상", "중", "하"], id: \.self) { Text($0).tag($0) }
                            if store.gradeOf(k, e) == "-" { Text("미정").tag("-") }
                            Text("없음").tag("")
                        }.accessibilityIdentifier("pick." + k)
                    }
                }
                if !store.mates(e.id).isEmpty {
                    Section("다른 팀원") { ForEach(store.mates(e.id), id: \.who) { m in LabeledContent(m.who, value: m.text == "방문완료" ? m.text : m.text == "미정" ? "날짜 미정" : m.text + " 방문 예정") } }
                }
                Section("미팅") {
                    ForEach(store.meetings.filter { !$0.n.isEmpty && norm($0.n) == e.id }) { m in Button { meeting = m } label: { LabeledContent(m.title, value: "\(dayLabel(m.d)) \(m.s)") }.foregroundStyle(.primary) }
                    Button { var m = Meeting(); m.n = e.name; m.title = e.name + " 미팅"; m.place = store.place(e); m.att = [store.who]; if let d, d != "pool" { m.d = d }; meeting = m } label: { Label("미팅 추가", systemImage: "plus") }
                }
                if !e.intro.isEmpty { Section("소개") { Text(e.intro) } }
                if !e.cats.isEmpty { Section("분야") { Text(e.cats.replacingOccurrences(of: ";", with: " ·")).font(.subheadline).foregroundStyle(.secondary) } }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(e.name).navigationBarTitleDisplayMode(.inline)
            .sheet(item: $meeting) { MeetingEditor(m: $0) }
    }
}

/// 기업 목록을 붙여넣으면 이름을 찾아서 한 번에 담기
struct PasteView: View {
    struct Hit: Identifiable { let typed: String; let e: Exhibitor; var id: String { e.id } }
    struct Miss: Identifiable { let id: String; let near: [Exhibitor] }
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State var text = ""
    @State var found: [Hit] = []
    @State var missing: [Miss] = []
    @State var checked = false
    var body: some View {
        NavigationStack {
            Form {
                Section { TextEditor(text: $text).frame(minHeight: 130).autocorrectionDisabled().textInputAutocapitalization(.never).accessibilityIdentifier("paste.text") }
                    footer: { Text("한 줄에 하나씩, 또는 쉼표로 구분해서 붙여넣으세요.") }
                if !checked { Section { Button("기업 찾기") { search() }.disabled(norm(text).isEmpty).accessibilityIdentifier("paste.find") } }
                if checked && !missing.isEmpty { Section("못 찾은 이름 \(missing.count)") { ForEach(missing) { missRow($0) } } }
                if checked && !found.isEmpty {
                    Section { ForEach(boothDays + ["pool"], id: \.self) { d in Button(dayName(d) + "에 담기") { store.assign(found.map(\.id), to: d); dismiss() }.accessibilityIdentifier("paste." + d) } }
                    Section("찾은 기업 \(found.count)") { ForEach(found) { row($0) }.onDelete { found.remove(atOffsets: $0) } }
                }
            }
            .navigationTitle("목록 붙여넣기").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("닫기") { dismiss() } } }
            .onChange(of: text) { checked = false }
        }
    }
    private func row(_ h: Hit) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(h.e.name)
            Text((norm(h.typed) == h.id ? "" : "입력: \(h.typed) · ") + store.place(h.e)).font(.caption).foregroundStyle(.secondary)
        }
    }
    /// 정확히 같은 이름, 그 이름으로 시작하는 곳 순. 후보가 여럿이라 애매하면 직접 고르게
    private func look(_ t: String) -> (hit: Exhibitor?, near: [Exhibitor]) {
        let k = norm(t)
        let near = store.data.ex.filter { $0.id.hasPrefix(k) }
        if let e = near.first(where: { $0.id == k }) { return (e, near) }
        if k.count < 3 { return (nil, near) }
        let known = near.filter { store.rank($0) < 9 }
        return (known.count == 1 ? known[0] : near.count == 1 ? near[0] : nil, known + near.filter { store.rank($0) >= 9 })
    }
    private func search() {
        found = []; missing = []
        let tails: Set<String> = ["inc", "ltd", "llc", "corp", "co", "coltd", "limited"]
        for raw in text.components(separatedBy: .newlines) {
            // 회사 이름 안에 쉼표가 있을 수 있어서 한 줄을 통째로 먼저 찾음
            var parts = [raw]
            if raw.contains(where: { ",;\t".contains($0) }) && look(raw).hit == nil {
                parts = raw.components(separatedBy: CharacterSet(charactersIn: ",;\t")).filter { !tails.contains(norm($0)) }
            }
            for p in parts {
                let t = p.trimmingCharacters(in: .whitespacesAndNewlines)
                if norm(t).isEmpty { continue }
                let r = look(t)
                if let e = r.hit { add(t, e) } else if !missing.contains(where: { $0.id == t }) { missing.append(Miss(id: t, near: Array(r.near.prefix(10)))) }
            }
        }
        checked = true
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
    private func add(_ t: String, _ e: Exhibitor) { if !found.contains(where: { $0.id == e.id }) { found.append(Hit(typed: t, e: e)) } }
    @ViewBuilder private func missRow(_ m: Miss) -> some View {
        if m.near.isEmpty { Text(m.id).foregroundStyle(.secondary) } else {
            Menu { ForEach(m.near) { e in Button(e.name) { add(m.id, e); missing.removeAll { $0.id == m.id } } } } label: { LabeledContent(m.id, value: "후보 \(m.near.count)곳에서 고르기") }
        }
    }
}
