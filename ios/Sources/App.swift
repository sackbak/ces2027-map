import SwiftUI

@main struct CESRouteApp: App {
    @StateObject private var store = Store()
    var body: some Scene {
        WindowGroup { RootView().environmentObject(store).environment(\.locale, Locale(identifier: "ko_KR")).task { await store.start() } }
    }
}

struct RootView: View {
    @EnvironmentObject var store: Store
    @Environment(\.scenePhase) var phase
    var body: some View {
        TabView(selection: $store.tab) {
            SummaryView().tabItem { Label("요약", systemImage: "square.grid.2x2") }.tag(Tab.sum)
            NavigationStack { CompanyList(title: "기업", big: false) }.tabItem { Label("기업", systemImage: "magnifyingglass") }.tag(Tab.find)
            ScheduleView().tabItem { Label("일정", systemImage: "calendar") }.tag(Tab.cal)
            NavigationStack { MapScreen() }.tabItem { Label("지도", systemImage: "map") }.tag(Tab.map)
        }
        .overlay(alignment: .bottom) {
            if !store.toast.isEmpty {
                HStack(spacing: 14) {
                    Text(store.toast).lineLimit(1).minimumScaleFactor(0.8)
                    if store.undo != nil { Button("되돌리기") { store.runUndo() }.foregroundStyle(.blue).fixedSize().accessibilityIdentifier("undo") }
                }
                .font(.subheadline.weight(.semibold)).padding(.horizontal, 18).padding(.vertical, 12)
                    .background(.regularMaterial, in: Capsule()).shadow(color: .black.opacity(0.16), radius: 10, y: 3).padding(.horizontal, 20).padding(.bottom, 66)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.snappy, value: store.toast)
        .sheet(isPresented: Binding(get: { store.who.isEmpty }, set: { _ in })) { WhoView().interactiveDismissDisabled() }
        .onChange(of: phase) { _, p in if p == .active { Task { await store.sync() } } }
    }
}

struct WhoView: View {
    @EnvironmentObject var store: Store
    @State var pick = ""
    @State var pin = ""
    @State var first = ""
    @State var note = ""
    @State var bring = true
    @FocusState var typing: Bool
    private var fresh: Bool { store.pins[pick] == nil }
    private var prompt: String { !fresh ? "비밀번호 4자리" : first.isEmpty ? "사용할 비밀번호 4자리" : "한 번 더 입력" }
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(accounts, id: \.self) { a in
                        Button { pick = a; pin = ""; first = ""; note = ""; typing = true } label: {
                            HStack(spacing: 10) {
                                Text(a).font(.headline).foregroundStyle(Color.primary)
                                Text(accountRole[a] ?? "").font(.subheadline).foregroundStyle(.secondary)
                                Spacer()
                                if pick == a { Image(systemName: "checkmark").fontWeight(.semibold) }
                            }.contentShape(Rectangle())
                        }.accessibilityIdentifier("acct." + a)
                    }
                } footer: { Text("동선은 계정별로 저장됩니다. 팀원 동선은 일정의 '팀'에서 볼 수 있습니다.") }
                if !pick.isEmpty {
                    if store.lastSync == nil {
                        Section { HStack(spacing: 10) { ProgressView(); Text("연결 중. 처음에는 인터넷이 필요합니다.").foregroundStyle(.secondary) } }
                    } else {
                        Section {
                            VStack(spacing: 14) {
                                Text(prompt).font(.subheadline.weight(.semibold))
                                HStack(spacing: 18) { ForEach(0..<4, id: \.self) { i in Circle().fill(i < pin.count ? Color.blue : Color(.systemGray4)).frame(width: 15, height: 15) } }
                                if !fresh { Text("잊었다면 팀원 기기의 설정에서 초기화할 수 있습니다.").font(.caption).foregroundStyle(.secondary) }
                                if !note.isEmpty { Text(note).font(.footnote).foregroundStyle(.red) }
                            }
                            .frame(maxWidth: .infinity).padding(.vertical, 12).contentShape(Rectangle()).onTapGesture { typing = true }
                            .background { TextField("", text: $pin).keyboardType(.numberPad).textContentType(.oneTimeCode).focused($typing).opacity(0.02).accessibilityIdentifier("pin") }
                        } footer: { if fresh { Text("다음부터 이 비밀번호로 들어갑니다. 이 기기에서는 다시 묻지 않습니다. 휴대폰이나 카드와 다른 번호를 권장합니다.") } }
                        if let old = store.legacy { Section { Toggle("이 기기의 동선 \(old.count)곳 가져오기", isOn: $bring) } }
                    }
                }
            }
            .navigationTitle("계정 선택")
            .onChange(of: pin) { typed() }
        }
    }
    private func typed() {
        let d = String(pin.filter { $0.isASCII && $0.isNumber }.prefix(4))
        if d != pin { pin = d; return }
        if !d.isEmpty { note = "" }
        guard d.count == 4 else { return }
        if fresh && first.isEmpty { first = d; pin = ""; return }
        if fresh && first != d { first = ""; pin = ""; note = "번호가 서로 다릅니다. 다시 입력해 주세요."; return }
        if !store.login(pick, d, bring: bring) { pin = ""; note = "비밀번호가 맞지 않습니다." }
    }
}

/// 다른 팀원이 가는 곳이면 작게 표시
struct MateTags: View {
    @EnvironmentObject var store: Store
    let id: String
    var body: some View {
        ForEach(store.mates(id), id: \.who) { m in
            Text(m.who + " " + m.text).font(.caption2.weight(.semibold)).padding(.horizontal, 5).padding(.vertical, 2)
                .foregroundStyle(Color.secondary).background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 4)).fixedSize()
        }
    }
}

struct Check: View {
    let on: Bool; var color: Color = .blue
    var body: some View { Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(on ? color : Color(.systemGray3)).frame(width: 30, height: 30) }
}
func gradeColor(_ g: String) -> Color { g == "상" ? .red : g == "중" ? .orange : .gray }
func dayName(_ d: String) -> String { d == "pool" ? "날짜 미정" : "\(dayLabel(d)) (\(dayWeek(d)))" }
/// 목록 왼쪽의 상·중·하. 누르면 바로 바꿈
struct GradeMenu: View {
    @EnvironmentObject var store: Store
    let k: String
    let e: Exhibitor
    var body: some View {
        let cur = store.gradeOf(k, e), c = gradeColor(cur)
        Menu {
            ForEach(["상", "중", "하"], id: \.self) { g in Button { store.setGrade(k, [e.id], g) } label: { if g == cur { Label(g, systemImage: "checkmark") } else { Text(g) } } }
            Button("리스트에서 빼기", role: .destructive) { store.setGrade(k, [e.id], "") }
        } label: {
            Text(cur).font(.subheadline.weight(.bold)).foregroundStyle(c).frame(width: 34, height: 34).background(c.opacity(0.13), in: RoundedRectangle(cornerRadius: 9)).contentShape(Rectangle())
        }.menuOrder(.fixed).accessibilityIdentifier("grade." + e.id)
    }
}
struct PriorityTags: View {
    @EnvironmentObject var store: Store
    let e: Exhibitor
    var skip = ""
    var body: some View {
        let t = store.info(e)
        ForEach([("전략", "s"), ("투자", "i")], id: \.1) { l, k in
            if k != skip, let v = t[k], !v.isEmpty {
                let c = gradeColor(v)
                Text(l + " " + v).font(.caption2.weight(.semibold)).padding(.horizontal, 5).padding(.vertical, 2).foregroundStyle(c).background(c.opacity(0.13), in: RoundedRectangle(cornerRadius: 4)).fixedSize()
            }
        }
    }
}
/// 다녀왔는지 한 번에 체크
struct SeenButton: View {
    @EnvironmentObject var store: Store
    let id: String
    var body: some View {
        let on = store.isSeen(id)
        Button { store.toggleSeen(id) } label: { Check(on: on, color: .green).frame(width: 44, height: 44).contentShape(Rectangle()) }
            .buttonStyle(.plain).accessibilityLabel("방문완료").accessibilityValue(on ? "체크됨" : "안 됨").accessibilityIdentifier("seen." + id)
    }
}
/// 여러 개 골라서 한 번에 담기·빼기·체크
struct BulkBar: View {
    @EnvironmentObject var store: Store
    @Binding var picked: Set<String>
    @Binding var selecting: Bool
    var visible: [String]
    /// 전략 s, 투자 i 목록이면 상·중·하도 바꿀 수 있음
    var list: String?
    var body: some View {
        let seen = !picked.isEmpty && picked.allSatisfy { store.isSeen($0) }
        let mine = picked.contains { store.dayOf($0) != nil }
        HStack(spacing: 0) {
            Menu { ForEach(boothDays + ["pool"], id: \.self) { d in Button(dayName(d)) { go(d) } } } label: { face("날짜", "calendar") }.menuOrder(.fixed).accessibilityIdentifier("bulk.day")
            if let k = list {
                Menu { ForEach(["상", "중", "하"], id: \.self) { g in Button(g) { run { store.setGrade(k, $0, g) } } } } label: { face("우선순위", "flag") }.menuOrder(.fixed).accessibilityIdentifier("bulk.grade")
            }
            Button { run { store.mark($0, !seen) } } label: { face(seen ? "완료 취소" : "방문완료", "checkmark.circle") }.accessibilityIdentifier("bulk.seen")
            Button { go(nil) } label: { face("동선에서 빼기", "minus.circle") }.tint(.red).disabled(!mine).accessibilityIdentifier("bulk.remove")
        }
        .disabled(picked.isEmpty).padding(.horizontal, 8).padding(.vertical, 10).background(.regularMaterial)
        .onAppear { store.toast = ""; store.undo = nil }
    }
    private func face(_ t: String, _ icon: String) -> some View {
        VStack(spacing: 4) { Image(systemName: icon).font(.title3); Text(t).font(.caption.weight(.medium)).lineLimit(1).minimumScaleFactor(0.8) }.frame(maxWidth: .infinity).contentShape(Rectangle())
    }
    private func go(_ d: String?) {
        if d != nil && picked.count > 300 { store.say("한 번에 300곳까지 담을 수 있습니다"); return }
        run { store.assign($0, to: d) }
    }
    /// 끝나면 선택 모드도 닫음. 되돌리기는 알림에서
    private func run(_ f: ([String]) -> Void) {
        f(visible.filter(picked.contains) + picked.subtracting(visible))
        picked = []; withAnimation { selecting = false }
    }
}

/// 왼쪽 위 전체 선택
struct SelectAll: View {
    @Binding var picked: Set<String>
    let visible: [String]
    var body: some View {
        let every = !visible.isEmpty && visible.allSatisfy(picked.contains)
        Button(every ? "전체 해제" : "전체 선택") { picked = every ? [] : Set(visible) }.fixedSize().accessibilityIdentifier("selectall")
    }
}
/// 지금 보이는 리스트를 전부 담거나 빼기. 날짜는 직접 고름
struct AllBar: View {
    @EnvironmentObject var store: Store
    let ids: [String]
    @State var removing = false
    var body: some View {
        let mine = ids.filter { store.dayOf($0) != nil }, rest = ids.filter { store.dayOf($0) == nil }
        HStack(spacing: 10) {
            Menu {
                Section("\(rest.count)곳을 담을 날짜") { ForEach(boothDays + ["pool"], id: \.self) { d in Button(dayName(d)) { store.assign(rest, to: d) } } }
            } label: { face("전체 담기", rest.count, .blue) }.menuOrder(.fixed).disabled(rest.isEmpty).accessibilityIdentifier("all.add")
            Button { removing = true } label: { face("전체 빼기", mine.count, .red) }.disabled(mine.isEmpty).accessibilityIdentifier("all.remove")
                .confirmationDialog("\(mine.count)곳을 내 동선에서 뺄까요?", isPresented: $removing, titleVisibility: .visible) { Button("전체 빼기", role: .destructive) { store.assign(mine, to: nil) } }
        }.buttonStyle(.plain)
    }
    private func face(_ t: String, _ n: Int, _ c: Color) -> some View {
        Text(n > 0 ? "\(t) \(n)" : t).font(.subheadline.weight(.semibold)).monospacedDigit().frame(maxWidth: .infinity).padding(.vertical, 11)
            .foregroundStyle(n > 0 ? c : Color(.tertiaryLabel)).background(n > 0 ? c.opacity(0.12) : Color(.tertiarySystemFill), in: Capsule()).contentShape(Capsule())
    }
}
