import SwiftUI

struct SummaryView: View {
    @EnvironmentObject var store: Store
    @State var settings = false
    private func bar(_ label: String, _ n: Int, _ total: Int, _ c: Color) -> some View {
        HStack(spacing: 10) {
            Text(label).frame(width: 104, alignment: .leading).lineLimit(1)
            GeometryReader { g in Capsule().fill(Color(.tertiarySystemFill)).overlay(alignment: .leading) { Capsule().fill(c).frame(width: max(4, g.size.width * Double(n) / Double(max(total, 1)))) } }.frame(height: 7)
            Text("\(n)").monospacedDigit().foregroundStyle(.secondary).frame(width: 52, alignment: .trailing)
        }.font(.subheadline)
    }
    var body: some View {
        let all = store.route.all, done = all.filter { store.isSeen($0.id) }.count
        let zones = Dictionary(grouping: store.data.ex, by: \.zone).mapValues(\.count)
        let nations = Dictionary(grouping: store.data.ex, by: \.country).mapValues(\.count).sorted { $0.value > $1.value }.prefix(6)
        NavigationStack {
            List {
                Section("내 동선") {
                    Button { store.tab = .map } label: {
                        HStack(spacing: 18) {
                            Gauge(value: Double(done), in: 0...Double(max(all.count, 1))) { EmptyView() } currentValueLabel: { Text("\(done)") }.gaugeStyle(.accessoryCircularCapacity).tint(.blue)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(all.count)곳 중 \(done)곳 방문").font(.headline).foregroundStyle(Color.primary)
                                Text(store.routeDays.map { "\(dayLabel($0)) \(store.route.days[$0]?.count ?? 0)" }.joined(separator: " · ") + " · 미정 \(store.route.pool.count)").font(.subheadline).foregroundStyle(.secondary)
                            }
                        }.padding(.vertical, 4)
                    }
                }
                Section("미팅") {
                    if store.meetings.isEmpty { Text("잡힌 미팅 없음").foregroundStyle(.secondary) }
                    ForEach(store.meetings) { m in Button { store.tab = .cal } label: { LabeledContent { Text("\(dayLabel(m.d)) \(m.s)") } label: { Text(m.title).foregroundStyle(Color.primary) } } }
                }
                Section("팀 리스트") {
                    ForEach([("s", "전략 리스트", Filter.strategy), ("i", "투자 리스트", Filter.invest)], id: \.0) { k, l, f in
                        NavigationLink { CompanyList(title: l, big: false, initial: f) } label: {
                            let g = store.data.ex.filter { store.onList(k, $0) }
                            LabeledContent { Text("\(g.count)") } label: { Text(l); Text(["상", "중", "하"].map { p in "\(p) \(g.filter { store.info($0)[k] == p }.count)" }.joined(separator: " · ")) }
                        }
                    }
                }
                Section("빅테크·대기업") {
                    ForEach(fieldOrder, id: \.self) { f in
                        NavigationLink { CompanyList(title: "빅테크", big: true, initial: .field(f)) } label: { LabeledContent(f, value: "\(store.team.values.filter { $0["f"] == f }.count)") }
                    }
                }
                Section("전시장") { ForEach(["LW", "LN", "LC", "LS", "VE", "FO"], id: \.self) { z in NavigationLink { CompanyList(title: zoneNames[z]!, big: false, initial: .zone(z)) } label: { bar(zoneNames[z]!, zones[z] ?? 0, zones.values.max() ?? 1, .indigo) } } }
                Section("국가") { ForEach(Array(nations), id: \.key) { k, v in NavigationLink { CompanyList(title: countryKR[k] ?? k, big: false, initial: .country(k)) } label: { bar(countryKR[k] ?? k, v, nations.first?.value ?? 1, .green) } } }
            }
            .navigationTitle("요약")
            .toolbar { Button { settings = true } label: { Image(systemName: "gearshape") } }
            .refreshable { await store.sync() }
            .sheet(isPresented: $settings) { SettingsView() }
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State var target: RouteSnapshot?
    private func when(_ t: Double) -> String { Date(timeIntervalSince1970: t / 1000).formatted(.dateTime.month().day().hour().minute()) }
    private func counts(_ r: RouteState) -> String { dayKeys.map { "\(dayLabel($0)) \(r.days[$0]?.count ?? 0)" }.joined(separator: " · ") + " · 미정 \(r.pool.count)" }
    var body: some View {
        NavigationStack {
            Form {
                Section { LabeledContent("이름", value: store.who); Button("이름 바꾸기") { dismiss(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { store.setWho("") } } }
                    footer: { Text(store.online ? "웹이랑 15초마다 맞춰져." : "지금 오프라인. 기기에 저장된 걸로 보여주는 중이야.") }
                Section {
                    NavigationLink("동선 저장 기록") {
                        List(store.history.prefix(60)) { h in Button { target = h } label: { VStack(alignment: .leading) { Text(when(h.id)).foregroundStyle(Color.primary); Text(counts(h.state)).font(.caption).foregroundStyle(.secondary) } } }
                            .navigationTitle("저장 기록")
                            .confirmationDialog("이 시점으로 되돌릴까?", isPresented: Binding(get: { target != nil }, set: { if !$0 { target = nil } }), titleVisibility: .visible, presenting: target) { h in Button("되돌리기") { store.restore(h) } }
                    }
                    NavigationLink("팀 리스트 변경 기록") {
                        List(store.changes) { c in
                            HStack {
                                VStack(alignment: .leading) { Text(c.name); Text("\(c.list == "s" ? "전략" : "투자") \(c.add ? "추가" : "뺌") · \(c.by) · \(when(c.ts))").font(.caption).foregroundStyle(.secondary) }
                                Spacer()
                                if store.onList(c.list, store.ex(c.name)) == c.add { Button("되돌리기") { store.setList(c.list, store.ex(c.name), !c.add) }.buttonStyle(.borderless) }
                            }
                        }.navigationTitle("변경 기록")
                    }
                }
            }.navigationTitle("설정").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .confirmationAction) { Button("완료") { dismiss() } } }
        }
    }
}

struct ScheduleView: View {
    @EnvironmentObject var store: Store
    @State var day = "d6"
    @State var show = 0
    @State var selecting = false
    @State var picked = Set<String>()
    @State var detail: Exhibitor?
    @State var meeting: Meeting?
    var body: some View {
        let rows = store.timeline(day)
        let stops = store.route.days[day] ?? []
        let evs = rows.filter { if case .event = $0.kind { return true } else { return false } }
        NavigationStack {
            List {
                Section {
                    Picker("날짜", selection: $day) { ForEach(allDays, id: \.self) { Text("\(dayLabel($0)) \(dayWeek($0))").tag($0) } }.pickerStyle(.segmented)
                    Picker("보기", selection: $show) { Text("전체").tag(0); Text("미팅 \(store.meetings(on: day).count)").tag(1); Text("볼 곳 \(stops.count)").tag(2) }.pickerStyle(.segmented)
                }.listRowBackground(Color.clear).listRowInsets(EdgeInsets()).listRowSeparator(.hidden)
                if show != 2 && !selecting && !evs.isEmpty { Section { ForEach(evs) { r in row(r, 0) } } header: { head("미팅", evs.count, .pink) } }
                Section {
                    if show != 1 { ForEach(rows) { r in if case .event(let t, let s, _, _, _) = r.kind { if show == 0 && !selecting && !stops.isEmpty { marker(s, t) } } else { row(r, stops.count) } } }
                    if (show == 1 ? evs.isEmpty : (show == 2 ? stops.isEmpty : rows.isEmpty)) { Text(!boothDays.contains(day) ? "잡힌 미팅 없음" : "아직 비어 있어. 기업이나 빅테크 탭에서 담아줘.").foregroundStyle(.secondary) }
                } header: { if show != 1 && !stops.isEmpty { head("볼 곳", stops.count, dayColor(day)) } } footer: { if !boothDays.contains(day) { Text("1/4, 1/5는 미디어데이라 전시장이 안 열어. 미팅만 잡을 수 있어.") } else if !stops.isEmpty { Text("담을 때마다 미팅 시간에 맞춰 순서가 다시 짜져. 길게 누르면 순서를 직접 옮길 수 있어.") } }
            }
            .navigationTitle("일정")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if !stops.isEmpty { Button(selecting ? "완료" : "선택") { withAnimation { selecting.toggle() }; picked = [] } }
                    if !selecting { Menu { Button { var m = Meeting(); m.d = day; m.who = store.who; meeting = m } label: { Label("미팅 추가", systemImage: "person.2") }; if stops.count > 1 { Button { store.reoptimize(day) } label: { Label("추천 순서로 다시 짜기", systemImage: "arrow.triangle.swap") } } } label: { Image(systemName: "plus") } }
                }
            }
            .safeAreaInset(edge: .bottom) { if selecting { BulkBar(picked: $picked, visible: stops.map(\.id)) } }
            .onChange(of: day) { selecting = false; picked = [] }
            .sheet(item: $detail) { CompanyDetail(e: $0) }
            .sheet(item: $meeting) { MeetingEditor(m: $0) }
        }
    }
    private func head(_ t: String, _ n: Int, _ c: Color) -> some View {
        HStack(spacing: 7) { RoundedRectangle(cornerRadius: 2).fill(c).frame(width: 4, height: 15); Text("\(t) \(n)").font(.headline).foregroundStyle(Color.primary) }.textCase(nil)
    }
    /// 볼 곳 사이에 미팅이 끼는 자리
    private func marker(_ s: String, _ t: String) -> some View {
        HStack(spacing: 8) { Text(s).monospacedDigit(); Text(t).lineLimit(1); Rectangle().fill(Color.pink.opacity(0.4)).frame(height: 1) }
            .font(.caption.weight(.semibold)).foregroundStyle(.pink).listRowSeparator(.hidden)
    }
    @ViewBuilder private func row(_ r: TimelineRow, _ n: Int) -> some View {
        switch r.kind {
        case .event(let title, let s, let e, let place, let m):
            HStack(spacing: 12) {
                VStack { Text(s).font(.subheadline.weight(.semibold)); Text(e).font(.caption).foregroundStyle(.secondary) }.monospacedDigit().frame(width: 46)
                VStack(alignment: .leading, spacing: 3) { HStack { Text(m == nil ? "일정" : "미팅").font(.caption2.weight(.bold)).padding(.horizontal, 6).padding(.vertical, 2).foregroundStyle(.white).background(m == nil ? .gray : .pink, in: RoundedRectangle(cornerRadius: 5)); Text(title).fontWeight(.medium) }; if !place.isEmpty { Text(place).font(.caption).foregroundStyle(.secondary) } }
            }.listRowBackground(Color.pink.opacity(0.08)).contentShape(Rectangle()).onTapGesture { meeting = m }
        case .stop(let i, let s, let e):
            HStack(spacing: 12) {
                if selecting { Check(on: picked.contains(s.id)) } else { Button { store.toggleSeen(s.id) } label: { Check(on: store.isSeen(s.id), color: .green) }.buttonStyle(.plain) }
                VStack(alignment: .leading, spacing: 3) { Text("\(i + 1). \(e.name)").lineLimit(1).foregroundStyle(store.isSeen(s.id) ? .secondary : .primary); Text(store.place(e)).font(.caption).foregroundStyle(.secondary) }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
            .onTapGesture { if selecting { if picked.remove(s.id) == nil { picked.insert(s.id) } } else { detail = e } }
            .swipeActions { if !selecting { Button("빼기", role: .destructive) { store.assign([s.id], to: nil) }; Button("미정") { store.assign([s.id], to: "pool") } } }
            .contextMenu { if i > 0 { Button("위로") { store.shift(day, i, -1) } }; if i < n - 1 { Button("아래로") { store.shift(day, i, 1) } }; Button("지도에서 보기") { store.focus = s.id; store.tab = .map } }
        }
    }
}

struct MeetingEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State var m: Meeting
    @State var confirm = false
    private func time(_ k: WritableKeyPath<Meeting, String>) -> Binding<Date> {
        Binding(get: { let v = Int(minutes(m[keyPath: k])); return Calendar.current.date(bySettingHour: v / 60, minute: v % 60, second: 0, of: Date()) ?? Date() },
                set: { let c = Calendar.current.dateComponents([.hour, .minute], from: $0); m[keyPath: k] = String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0) })
    }
    var body: some View {
        NavigationStack {
            Form {
                Section { TextField("제목 (예: Rhoda 저녁)", text: $m.title); if !m.n.isEmpty { LabeledContent("기업", value: m.n) } }
                Section {
                    Picker("날짜", selection: $m.d) { ForEach(allDays, id: \.self) { Text("\(dayLabel($0)) (\(dayWeek($0)))").tag($0) } }
                    DatePicker("시작", selection: time(\.s), displayedComponents: .hourAndMinute)
                    DatePicker("종료", selection: time(\.e), displayedComponents: .hourAndMinute)
                    TextField("장소", text: $m.place); TextField("참석", text: $m.who)
                }
                Section { TextField("메모", text: $m.memo, axis: .vertical).lineLimit(3...8) } footer: { Text("미팅은 팀 전체가 같이 봐. 메모도 공유 기록에 올라가니까 민감한 내용은 적지 마.") }
                if store.meetings.contains(where: { $0.id == m.id }) { Button("미팅 삭제", role: .destructive) { confirm = true } }
            }
            .navigationTitle("미팅").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("저장") { if m.title.isEmpty { m.title = "미팅" }; store.save(m); dismiss() } } }
            .confirmationDialog("팀 전체 일정에서 지워져.", isPresented: $confirm, titleVisibility: .visible) { Button("삭제", role: .destructive) { store.delete(m); dismiss() } }
        }
    }
}
