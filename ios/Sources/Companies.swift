import SwiftUI

enum Filter: Hashable {
    case all, mine, strategy, invest, top, unseen, country(String), zone(String), tag(String), field(String)
    var label: String {
        switch self {
        case .all: "전체"; case .mine: "내 동선"; case .strategy: "전략"; case .invest: "투자"; case .top: "우선순위 상"; case .unseen: "미방문"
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
    @State var filter: Filter?
    /// 전략·투자 안에서 상·중·하
    @State var level = ""
    @State var query = ""
    @State var selecting = false
    @State var picked = Set<String>()
    @State var detail: Exhibitor?

    /// 국가·전시장으로 들어와도 지금 조건이 버튼에 보이게
    private var chips: [Filter] { var c = base; if !c.contains(initial) { c.insert(initial, at: 1) }; return c }
    private var heading: String {
        guard !big, initial != .all, let f = filter, f != initial else { return title }
        return f == .all ? "전체 기업" : f.label
    }
    private var base: [Filter] {
        big ? [.all] + fieldOrder.map(Filter.field) + [.mine]
            : [.all, .strategy, .invest, .top, .mine, .unseen, .country("South Korea"), .country("United States"), .country("China"), .tag("로보틱스"), .tag("물류"), .tag("혁신상")]
    }
    private var current: Filter { filter ?? initial }
    private var fillKey: String? { switch current { case .strategy: "s"; case .invest: "i"; default: nil } }
    private func match(_ e: Exhibitor) -> Bool {
        switch current {
        case .all: true
        case .mine: store.dayOf(e.id) != nil
        case .strategy: store.onList("s", e)
        case .invest: store.onList("i", e)
        case .top: store.rank(e) == 0
        case .unseen: !store.isSeen(e.id)
        case .country(let c): e.country == c
        case .zone(let z): e.zone == z
        case .tag(let t): e.tags.contains(t)
        case .field(let f): store.info(e)["f"] == f
        }
    }
    private var items: [Exhibitor] {
        let q = norm(query)
        var hits: [(e: Exhibitor, r: Int)] = []
        for e in store.data.ex {
            if big && store.info(e)["f"] == nil { continue }
            if !q.isEmpty && !e.key.contains(q) { continue }
            if let k = fillKey, !level.isEmpty, store.info(e)[k] != level { continue }
            if match(e) { hits.append((e: e, r: store.rank(e))) }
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
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(chips, id: \.self) { c in
                            Button(c.label) { filter = c; level = "" }.font(.subheadline.weight(.medium)).padding(.horizontal, 13).padding(.vertical, 7)
                                .foregroundStyle(current == c ? Color(.systemBackground) : .primary)
                                .background(current == c ? Color.primary : Color(.secondarySystemGroupedBackground), in: Capsule()).buttonStyle(.plain)
                        }
                    }
                }.scrollClipDisabled().listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            } footer: { Text("\(list.count)곳") }
            if fillKey != nil, store.ready {
                Section {
                    VStack(spacing: 10) {
                        Picker("등급", selection: $level) { Text("전체").tag(""); Text("상").tag("상"); Text("중").tag("중"); Text("하").tag("하") }.pickerStyle(.segmented)
                        if !selecting { AllBar(ids: list.map(\.id)) }
                    }
                }.listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            }
            if big {
                ForEach(fieldOrder, id: \.self) { f in
                    let g = list.filter { store.info($0)["f"] == f }
                    if !g.isEmpty { Section("\(f) \(g.count)") { ForEach(g) { row($0) } } }
                }
            } else { Section { ForEach(list) { row($0) } } }
        }
        .listSectionSpacing(.compact)
        .overlay { if store.ready && list.isEmpty { ContentUnavailableView("조건에 맞는 기업 없음", systemImage: "magnifyingglass") } else if !store.ready { ProgressView() } }
        .navigationTitle(selecting ? (picked.isEmpty ? "항목 선택" : "\(picked.count)곳 선택") : heading)
        .navigationBarBackButtonHidden(selecting)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "기업, 분야, 부스")
        .autocorrectionDisabled()
        .toolbar {
            if selecting { ToolbarItem(placement: .topBarLeading) { SelectAll(picked: $picked, visible: list.map(\.id)) } }
            ToolbarItem(placement: .topBarTrailing) { Button(selecting ? "완료" : "선택") { withAnimation { selecting.toggle() }; picked = [] } } }
        .safeAreaInset(edge: .bottom) { if selecting { BulkBar(picked: $picked, selecting: $selecting, visible: list.map(\.id)) } }
        .sheet(item: $detail) { CompanyDetail(e: $0) }
    }
    private func row(_ e: Exhibitor) -> some View {
        let t = store.info(e), d = store.dayOf(e.id)
        return HStack(spacing: 12) {
            if selecting { Check(on: picked.contains(e.id)) }
            VStack(alignment: .leading, spacing: 3) {
                Text(e.name).font(.body).lineLimit(1)
                HStack(spacing: 5) { PriorityTags(e: e); MateTags(id: e.id); Text(store.place(e)).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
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
        } label: {
            HStack(spacing: 4) { if store.isSeen(e.id) { Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(.green) }; Text(d.map(dayLabel) ?? "담기") }.font(.subheadline.weight(.semibold)).foregroundStyle(d.map(dayColor) ?? .blue)
                .padding(.horizontal, 13).padding(.vertical, 6).background(Color(.tertiarySystemFill), in: Capsule()).fixedSize()
        }
    }
}

struct CompanyDetail: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    let e: Exhibitor
    @State var meeting: Meeting?
    @State var removing: String?
    var body: some View {
        let t = store.info(e), d = store.dayOf(e.id)
        NavigationStack {
            List {
                Section {
                    HStack { PriorityTags(e: e); Text(countryKR[e.country] ?? e.country).foregroundStyle(.secondary) }
                    LabeledContent("구역", value: store.area(e))
                    LabeledContent("부스") { Text(e.booth.isEmpty ? "미정" : e.booth).multilineTextAlignment(.trailing) }
                    if store.loc(e) != nil { Button { dismiss(); store.showOnMap(e.id, detail: true) } label: { Label("지도에서 보기", systemImage: "map") } }
                }
                Section("내 동선") {
                    ForEach(boothDays + ["pool"], id: \.self) { k in
                        Button { store.assign([e.id], to: k) } label: { HStack { Circle().fill(dayColor(k)).frame(width: 9); Text(k == "pool" ? "날짜 미정" : "\(dayLabel(k)) (\(dayWeek(k)))").foregroundStyle(Color.primary); Spacer(); if d == k { Image(systemName: "checkmark").fontWeight(.semibold) } } }
                    }
                    if d != nil {
                        Button("동선에서 빼기", role: .destructive) { store.assign([e.id], to: nil) }
                        Button(store.isSeen(e.id) ? "방문완료 취소" : "방문완료") { store.toggleSeen(e.id) }
                    }
                }
                if !(t["pt"] ?? "").isEmpty || !(t["y"] ?? "").isEmpty {
                    Section("주목 포인트") {
                        if let p = t["pt"], !p.isEmpty { Text(p) }
                        let m = ["y", "p", "g"].compactMap { t[$0] }.filter { !$0.isEmpty }.joined(separator: " · ")
                        if !m.isEmpty { Text(m).font(.subheadline).foregroundStyle(.secondary) }
                    }
                }
                Section("팀 리스트 (공유)") {
                    ForEach([("s", "전략 리스트"), ("i", "투자 리스트")], id: \.0) { k, l in
                        Toggle(l, isOn: Binding(get: { store.onList(k, e) }, set: { on in if on { store.setList(k, e, true) } else { removing = k } }))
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
            .navigationTitle(e.name).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("완료") { dismiss() } } }
            .confirmationDialog("팀 리스트에서 제외됩니다. 변경 기록은 남습니다.", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), titleVisibility: .visible, presenting: removing) { k in Button("리스트에서 빼기", role: .destructive) { store.setList(k, e, false) } }
            .sheet(item: $meeting) { MeetingEditor(m: $0) }
        }
    }
}
