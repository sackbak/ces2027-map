import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State var target: RouteSnapshot?
    @State var asking = false
    @State var reset: String?
    @State var newPin = ""
    @State var newName = ""
    @State var naming = false
    private func when(_ t: Double) -> String { Date(timeIntervalSince1970: t / 1000).formatted(.dateTime.month().day().hour().minute()) }
    private func counts(_ r: RouteState) -> String { dayKeys.map { "\(dayLabel($0)) \(r.days[$0]?.count ?? 0)" }.joined(separator: " · ") + " · 미정 \(r.pool.count)" }
    var body: some View {
        NavigationStack {
            Form {
                Section { LabeledContent("이름", value: store.nm(store.who)); Button("이름 변경") { newName = store.nm(store.who); naming = true }; Button("비밀번호 변경") { newPin = ""; asking = true }; Button("계정 전환") { dismiss(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { store.setWho("") } } }
                    footer: { Text(store.online ? "15초마다 자동으로 동기화됩니다." : "오프라인입니다. 기기에 저장된 내용을 표시합니다.") }
                Section { ForEach(store.others.filter { store.pins[$0] != nil }, id: \.self) { a in Button("\(store.nm(a)) 비밀번호 초기화") { reset = a } } }
                    footer: { if store.others.contains(where: { store.pins[$0] != nil }) { Text("팀원이 비밀번호를 잊었을 때 사용합니다. 동선은 그대로 유지됩니다.") } }
                Section {
                    NavigationLink("동선 저장 기록") {
                        List(store.history.prefix(60)) { h in Button { target = h } label: { VStack(alignment: .leading) { Text(when(h.id)).foregroundStyle(Color.primary); Text(counts(h.state)).font(.caption).foregroundStyle(.secondary) } } }
                            .navigationTitle("저장 기록")
                            .confirmationDialog("이 시점으로 되돌릴까요?", isPresented: Binding(get: { target != nil }, set: { if !$0 { target = nil } }), titleVisibility: .visible, presenting: target) { h in Button("되돌리기") { store.restore(h) } }
                    }
                    NavigationLink("팀 리스트 변경 기록") {
                        List(store.changes) { c in
                            HStack {
                                VStack(alignment: .leading) { Text(c.name); Text("\(listNames[c.list] ?? "") \(["", "-"].contains(c.grade) ? (c.add ? "추가" : "제외") : c.grade + "으로 변경") · \(store.nm(c.by)) · \(when(c.ts))").font(.caption).foregroundStyle(.secondary) }
                                Spacer()
                                if c.grade.isEmpty, store.onList(c.list, store.ex(c.name)) == c.add { Button("되돌리기") { store.setList(c.list, store.ex(c.name), !c.add) }.buttonStyle(.borderless) }
                            }
                        }.navigationTitle("변경 기록")
                    }
                }
            }.navigationTitle("설정").navigationBarTitleDisplayMode(.inline)
                .alert("이름 변경", isPresented: $naming) {
                    TextField("이름", text: $newName)
                    Button("취소", role: .cancel) {}
                    Button("변경") { store.rename(newName) }
                } message: { Text("동선과 비밀번호는 그대로 유지됩니다.") }
                .alert("\(store.nm(reset ?? "")) 비밀번호를 초기화할까요?", isPresented: Binding(get: { reset != nil }, set: { if !$0 { reset = nil } }), presenting: reset) { a in
                    Button("취소", role: .cancel) {}
                    Button("초기화", role: .destructive) { store.resetPin(a) }
                } message: { _ in Text("다음 로그인 때 새 비밀번호를 만들게 됩니다.") }
                .alert("새 비밀번호 4자리", isPresented: $asking) {
                    TextField("숫자 4자리", text: $newPin).keyboardType(.numberPad)
                    Button("취소", role: .cancel) {}
                    Button("바꾸기") { if newPin.count == 4, newPin.allSatisfy({ $0.isASCII && $0.isNumber }) { store.changePin(newPin) } else { store.say("숫자 4자리를 입력하세요") } }
                }
               .toolbar { ToolbarItem(placement: .confirmationAction) { Button("완료") { dismiss() } } }
        }
    }
}

struct ScheduleView: View {
    @EnvironmentObject var store: Store
    @State var day = tripDay()
    @State var go: MapGo?
    @State var team = false
    @State var detail: Exhibitor?
    @State var meeting: Meeting?
    @State var picking = false
    @State var sending = false
    var body: some View {
        let rows = store.timeline(day)
        let stops = store.route.days[day] ?? []
        NavigationStack {
            List {
                Section {
                    Picker("누구", selection: $team) { Text("내 일정").tag(false); Text("팀").tag(true) }.pickerStyle(.segmented)
                    Picker("날짜", selection: $day) { ForEach(allDays, id: \.self) { Text("\(dayLabel($0)) \(dayWeek($0))").tag($0) } }.pickerStyle(.segmented)
                }.listRowBackground(Color.clear).listRowInsets(EdgeInsets()).listRowSeparator(.hidden)
                if team { teamPart } else { minePart(rows, stops) }
            }
            .navigationTitle("일정")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { var m = Meeting(); m.d = day; m.att = [store.who]; meeting = m } label: { Label("미팅 추가", systemImage: "person.2") }
                        Button { sending = true } label: { Label("캘린더로 보내기", systemImage: "calendar.badge.plus") }
                    } label: { Image(systemName: "plus") }.accessibilityIdentifier("cal.more")
                }
            }
            .onChange(of: store.today) { day = store.today }
            .onChange(of: store.calDay) { openDay() }
            .onAppear { openDay() }
            .navigationDestination(item: $detail) { CompanyDetail(e: $0) }
            .navigationDestination(item: $go) { MapScreen(go: $0) }
            .sheet(item: $meeting) { MeetingEditor(m: $0, mapLink: true) }
            .sheet(isPresented: $picking) { PickView() }
            .sheet(isPresented: $sending) { CalendarSend() }
        }
    }
    /// 이어서 도는 전시장 한 묶음, 또는 미팅 하나
    struct Part: Identifiable { let id, zone: String; var stops: [Stop] = []; var event: TimelineRow? }
    private func parts(_ rows: [TimelineRow]) -> [Part] {
        var out: [Part] = []
        for r in rows {
            switch r.kind {
            case .event: out.append(Part(id: r.id, zone: r.zone, event: r))
            case .stop(_, let s, _):
                if let k = out.indices.last, out[k].event == nil, out[k].zone == r.zone { out[k].stops.append(s) }
                else { out.append(Part(id: "z" + s.id, zone: r.zone, stops: [s])) }
            }
        }
        return out
    }
    @ViewBuilder private func minePart(_ rows: [TimelineRow], _ stops: [Stop]) -> some View {
        let c = store.cut(day, store.route)
        ForEach(["a", "p"], id: \.self) { h in
            let list = parts(rows.filter { $0.half == h })
            if !list.isEmpty { Section { ForEach(list) { p in if let e = p.event { eventRow(e) } else { partRow(p, h) } } } header: { head(h == "a" ? "오전" : "오후", h == "a" ? c : stops.count - c, dayColor(day)) } }
        }
        if stops.isEmpty && (rows.isEmpty || boothDays.contains(day)) { Section { if boothDays.contains(day) { Button { picking = true } label: { Label("리스트에서 담기", systemImage: "checklist") }.accessibilityIdentifier("cal.pick") } else { Text("예정된 미팅 없음").foregroundStyle(.secondary) } } }
        Section { EmptyView() } footer: {
            if !boothDays.contains(day) { Text("1/4, 1/5는 미디어데이로 전시장이 열리지 않습니다.") }
            else if !stops.isEmpty { Text("누르면 지도에서 기업 목록이 열립니다. 순서와 오전·오후는 지도에서 바꿀 수 있습니다.") }
        }
    }
    private func partRow(_ p: Part, _ h: String) -> some View {
        let went = p.stops.filter { store.isSeen($0.id) }.count, n = p.stops.count
        let names = p.stops.prefix(2).map(\.n).joined(separator: ", ") + (n > 2 ? " 외 \(n - 2)곳" : "")
        return Button { go = MapGo(day: day, half: h, from: (p.stops.first { !store.isSeen($0.id) } ?? p.stops.first)?.id) } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) { Text((zoneNames[p.zone] ?? "기타").replacingOccurrences(of: "LVCC ", with: "")).fontWeight(.semibold).foregroundStyle(Color.primary); Text("\(n)곳").fontWeight(.semibold).foregroundStyle(dayColor(day)) }
                    Text(names).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                if went > 0 { Text(went == n ? "방문완료" : "방문 \(went)").font(.subheadline).foregroundStyle(went == n ? Color.green : Color.secondary).fixedSize() }
                Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(Color(.tertiaryLabel))
            }.padding(.vertical, 3).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("part." + h + "." + p.zone)
    }
    /// 세 명이 이날 어디 가는지. 보기만
    @ViewBuilder private var teamPart: some View {
        ForEach(store.people, id: \.self) { a in
            let st = store.routeOf(a).days[day] ?? [], ms = store.meetings(of: a, on: day)
            Section {
                ForEach(ms) { m in
                    HStack(spacing: 12) {
                        Text(m.s).font(.subheadline.weight(.bold)).monospacedDigit().foregroundStyle(.pink).frame(width: 46, alignment: .leading)
                        VStack(alignment: .leading, spacing: 2) { Text(m.title).fontWeight(.medium).lineLimit(1); if !m.place.isEmpty { Text(m.place).font(.caption).foregroundStyle(.secondary).lineLimit(1) } }
                    }.contentShape(Rectangle()).onTapGesture { meeting = m }
                }
                if st.isEmpty { if ms.isEmpty { Text("예정 없음").foregroundStyle(.secondary) } } else {
                    DisclosureGroup {
                        ForEach(Array(st.enumerated()), id: \.element.id) { i, s in
                            let went = store.seenBy(a, s.id), e = store.ex(s.n)
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 2) { Text("\(i + 1). \(e.name)").lineLimit(1).foregroundStyle(went ? .secondary : .primary); Text(store.place(e)).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                                Spacer(minLength: 0)
                                if went { Image(systemName: "checkmark").font(.subheadline.weight(.bold)).foregroundStyle(.green) }
                            }.contentShape(Rectangle()).onTapGesture { detail = e }
                        }
                    } label: { Text("방문 예정 \(st.count) · 방문완료 \(st.filter { store.seenBy(a, $0.id) }.count)").fontWeight(.medium) }
                    Button { go = MapGo(who: a, day: day) } label: { Label("지도에서 보기", systemImage: "map") }.accessibilityIdentifier("team.map." + a)
                }
            } header: {
                HStack(spacing: 6) { Text(store.nm(a)).font(.headline).foregroundStyle(Color.primary); if a == store.who { Text("나").font(.subheadline) } }.textCase(nil)
            }
        }
    }
    private func openDay() { if let d = store.calDay { day = d; team = false; store.calDay = nil } }
    private func head(_ t: String, _ n: Int, _ c: Color) -> some View {
        HStack(spacing: 7) { RoundedRectangle(cornerRadius: 2).fill(c).frame(width: 4, height: 15); Text(n > 0 ? "\(t) \(n)" : t).font(.headline).foregroundStyle(Color.primary) }.textCase(nil)
    }
    @ViewBuilder private func eventRow(_ r: TimelineRow) -> some View {
        if case .event(let title, let s, let e, let place, let m) = r.kind {
            HStack(spacing: 12) {
                VStack { Text(s).font(.subheadline.weight(.semibold)); Text(e).font(.caption).foregroundStyle(.secondary) }.monospacedDigit().frame(width: 46)
                VStack(alignment: .leading, spacing: 3) { HStack { Text(m == nil ? "일정" : "미팅").font(.caption2.weight(.bold)).padding(.horizontal, 6).padding(.vertical, 2).foregroundStyle(.white).background(m == nil ? .gray : .pink, in: RoundedRectangle(cornerRadius: 5)); Text(title).fontWeight(.medium) }; if !place.isEmpty { Text(place).font(.caption).foregroundStyle(.secondary) } }
            }.listRowBackground(Color.pink.opacity(0.08)).contentShape(Rectangle()).onTapGesture { meeting = m }
        }
    }
}

struct MeetingEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State var m: Meeting
    var mapLink = false
    @State var confirm = false
    private func time(_ k: WritableKeyPath<Meeting, String>) -> Binding<Date> {
        Binding(get: { let v = Int(minutes(m[keyPath: k])); return Calendar.current.date(bySettingHour: v / 60, minute: v % 60, second: 0, of: Date()) ?? Date() },
                set: {
                    let c = Calendar.current.dateComponents([.hour, .minute], from: $0); m[keyPath: k] = String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
                    if k == \Meeting.s, badTime { let v = min(Int(minutes(m.s)) + 60, 1439); m.e = String(format: "%02d:%02d", v / 60, v % 60) }
                })
    }
    private var badTime: Bool { !m.e.isEmpty && minutes(m.e) < minutes(m.s) }
    var body: some View {
        NavigationStack {
            Form {
                Section { TextField("제목 (예: Rhoda 저녁)", text: $m.title); if !m.n.isEmpty { LabeledContent("기업", value: m.n); if mapLink && store.loc(store.ex(m.n)) != nil { NavigationLink { MapScreen(go: MapGo(id: store.ex(m.n).id)) } label: { Label("지도에서 보기", systemImage: "map") } } } }
                Section {
                    Picker("날짜", selection: $m.d) { ForEach(allDays, id: \.self) { Text("\(dayLabel($0)) (\(dayWeek($0)))").tag($0) } }
                    DatePicker("시작", selection: time(\.s), displayedComponents: .hourAndMinute)
                    DatePicker("종료", selection: time(\.e), displayedComponents: .hourAndMinute)
                    TextField("장소", text: $m.place); TextField("그 외 참석자", text: $m.who)
                } footer: { if badTime { Text("종료 시간이 시작보다 빠릅니다.").foregroundStyle(.red) } }
                Section("참석 팀원") {
                    ForEach(store.people, id: \.self) { a in
                        Button { if m.att.contains(a) { m.att.removeAll { $0 == a } } else { m.att.append(a) } } label: {
                            HStack { Text(store.nm(a)).foregroundStyle(Color.primary); Spacer(); if m.att.contains(a) { Image(systemName: "checkmark").fontWeight(.semibold) } }.contentShape(Rectangle())
                        }
                    }
                }
                Section { TextField("메모", text: $m.memo, axis: .vertical).lineLimit(3...8) } footer: { Text("참석 팀원의 일정에만 표시됩니다. 선택하지 않으면 모두에게 표시됩니다. 메모는 공유되니 민감한 내용은 적지 마세요.") }
                if store.meetings.contains(where: { $0.id == m.id }) { Button("미팅 삭제", role: .destructive) { confirm = true } }
            }
            .navigationTitle("미팅").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("저장") { if m.title.isEmpty { m.title = "미팅" }; store.save(m); dismiss() }.disabled(badTime) } }
            .confirmationDialog("모든 참석자의 일정에서 삭제됩니다.", isPresented: $confirm, titleVisibility: .visible) { Button("삭제", role: .destructive) { store.delete(m); dismiss() } }
        }
    }
}
