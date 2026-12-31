import SwiftUI

/// 전략·투자·TES 리스트를 골라 한 번에 담기. 뺄 곳은 체크를 풀고 담음
struct PickView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State var biz: Set<String> = ["s"]
    @State var both = false
    /// 비면 상·중·하 전부
    @State var level: Set<String> = []
    @State var off = Set<String>()
    /// 비면 시트 날짜대로
    @State var day = ""
    private let order = ["상", "중", "하"]
    private func best(_ e: Exhibitor) -> String? {
        let g = biz.map { store.gradeOf($0, e) }.filter { !$0.isEmpty }
        if g.isEmpty || (both && g.count < biz.count) { return nil }
        return order.first { g.contains($0) } ?? "-"
    }
    private var found: [(e: Exhibitor, g: String)] {
        var a: [(e: Exhibitor, g: String)] = []
        for e in store.data.ex { if let g = best(e) { a.append((e: e, g: g)) } }
        return a
    }
    var body: some View {
        let all = found
        let hits = all.filter { level.isEmpty || level.contains($0.g) }.sorted { a, b in
            let x = order.firstIndex(of: a.g) ?? 9, y = order.firstIndex(of: b.g) ?? 9
            return x != y ? x < y : a.e.name.localizedCaseInsensitiveCompare(b.e.name) == .orderedAscending
        }.map { $0.e }
        let free = hits.filter { store.dayOf($0.id) == nil }, on = free.filter { !off.contains($0.id) }
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            ForEach(["s", "i", "t"], id: \.self) { k in chip(listNames[k] ?? k, biz.contains(k) && !common) { tap(k) }.accessibilityIdentifier("pick.biz." + k) }
                            chip("전략·투자 공통", common) { biz = ["s", "i"]; both = true; off = [] }.accessibilityIdentifier("pick.both")
                        }
                        HStack(spacing: 8) {
                            chip("전체 \(all.count)", level.isEmpty) { level = [] }
                            ForEach(order, id: \.self) { g in chip("\(g) \(all.filter { $0.g == g }.count)", level.contains(g)) { if level.remove(g) == nil { level.insert(g) } }.accessibilityIdentifier("pick.level." + g) }
                        }
                    }.buttonStyle(.plain).padding(.horizontal, 6).padding(.vertical, 8)
                }.listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                Section {
                    ForEach(hits) { row($0) }
                } header: {
                    HStack {
                        Text("\(on.count)곳 선택").accessibilityIdentifier("pick.count")
                        Spacer()
                        if !free.isEmpty { Button(on.count == free.count ? "전체 해제" : "전체 선택") { if on.count == free.count { off.formUnion(free.map(\.id)) } else { off.subtract(free.map(\.id)) } }.font(.subheadline) }
                    }.textCase(nil)
                }
            }
            .listSectionSpacing(.compact)
            .navigationTitle("리스트에서 담기").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("닫기") { dismiss() } } }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 10) {
                    Picker("날짜", selection: $day) { Text("시트 날짜대로").tag(""); ForEach(boothDays + ["pool"], id: \.self) { Text(dayLabel($0)).tag($0) } }.pickerStyle(.segmented)
                    Button { store.fill(on.map(\.id), day); dismiss() } label: { Text("\(on.count)곳 담기").fontWeight(.semibold).frame(maxWidth: .infinity).padding(.vertical, 6) }
                        .buttonStyle(.borderedProminent).disabled(on.isEmpty).accessibilityIdentifier("pick.add")
                }.padding(.horizontal, 16).padding(.vertical, 10).background(.regularMaterial)
            }
        }
    }
    private var common: Bool { both }
    private func tap(_ k: String) {
        off = []
        if both { both = false; biz = [k]; return }
        if biz.contains(k) { if biz.count > 1 { biz.remove(k) } } else { biz.insert(k) }
    }
    private func chip(_ t: String, _ sel: Bool, _ f: @escaping () -> Void) -> some View {
        Button(action: f) {
            Text(t).font(.subheadline.weight(.medium)).lineLimit(1).fixedSize().padding(.horizontal, 13).padding(.vertical, 7)
                .foregroundStyle(sel ? Color.white : Color.primary).background(sel ? Color.blue : Color(uiColor: .secondarySystemGroupedBackground), in: Capsule()).contentShape(Capsule())
        }.accessibilityAddTraits(sel ? .isSelected : [])
    }
    private func row(_ e: Exhibitor) -> some View {
        let have = store.dayOf(e.id), to = day.isEmpty ? store.sheetDay(e) : day
        return HStack(spacing: 12) {
            Check(on: have != nil || !off.contains(e.id), color: have != nil ? .gray : .blue)
            VStack(alignment: .leading, spacing: 3) {
                Text(e.name).lineLimit(1).foregroundStyle(have != nil ? .secondary : .primary)
                HStack(spacing: 5) { PriorityTags(e: e); Text(store.place(e)).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
            }
            Spacer(minLength: 4)
            if let have { Text("담음 " + dayLabel(have)).font(.caption).foregroundStyle(.secondary).fixedSize() } else { Text(dayLabel(to)).font(.subheadline.weight(.semibold)).foregroundStyle(dayColor(to)).fixedSize() }
        }
        .contentShape(Rectangle())
        .onTapGesture { if have == nil { if off.remove(e.id) == nil { off.insert(e.id) } } }
        .accessibilityElement(children: .combine).accessibilityIdentifier("pick.row." + e.id)
    }
}

/// 출발점: 추천, 전시장, 기업 중에서 고르면 거기서부터 다시 순서를 짬
struct StartMenu: View {
    @EnvironmentObject var store: Store
    let day: String
    var after: () -> Void = {}
    var body: some View {
        let todo = (store.route.days[day] ?? []).filter { !store.isSeen($0.id) }
        let here = Set(todo.map { store.ex($0.n).zone }), zones = zoneSeq.filter { here.contains($0) }
        Menu {
            Button { store.reoptimize(day); after() } label: { if store.pickedStart(day) { Text("추천 순서로") } else { Label("추천 순서로", systemImage: "checkmark") } }
            ForEach(zones, id: \.self) { z in
                Menu(zoneNames[z] ?? "기타") {
                    Button("이 전시장부터") { store.startZone(day, z); after() }
                    Section("기업부터") { ForEach(todo.filter { store.ex($0.n).zone == z }) { s in Button(s.n) { store.startFrom(day, s.id); after() } } }
                }
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "flag.fill").foregroundStyle(dayColor(day))
                Text(store.pickedStart(day) ? "출발" : "추천 출발").foregroundStyle(Color(uiColor: .secondaryLabel)).fixedSize()
                Text(todo.first?.n ?? "모두 방문").fontWeight(.semibold).foregroundStyle(Color(uiColor: .label)).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                Text("변경").foregroundStyle(.blue).fixedSize()
            }.font(.subheadline).contentShape(Rectangle())
        }.buttonStyle(.plain).menuOrder(.fixed).disabled(todo.count < 2).accessibilityIdentifier("start")
    }
}
