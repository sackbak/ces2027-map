import SwiftUI
import LocalAuthentication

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
        .modifier(ListPrompt())
        .onChange(of: phase) { _, p in if p == .active { Task { await store.sync() } } }
    }
}

/// 리스트 이름 정하기
struct ListPrompt: ViewModifier {
    @EnvironmentObject var store: Store
    @State var cur = ListAsk()
    @State var on = false
    @State var text = ""
    func body(content: Content) -> some View {
        content
            .onChange(of: store.ask) { _, a in
                guard let a else { return }
                cur = a; text = a.edit.flatMap { e in store.lists.first { $0.id == e }?.name } ?? ""; on = true; store.ask = nil
            }
            .alert(cur.edit == nil ? "새 리스트" : "이름 바꾸기", isPresented: $on) {
                TextField("예: 베네시안 볼 곳", text: $text)
                Button("취소", role: .cancel) {}
                Button("저장") { store.nameList(cur, text) }
            }
    }
}
/// 내 리스트에 담기 메뉴 내용. 이미 담긴 리스트는 체크
struct ListItems: View {
    @EnvironmentObject var store: Store
    let ids: [String]
    var done: () -> Void = {}
    var body: some View {
        ForEach(store.lists) { l in
            let has = !ids.isEmpty && ids.allSatisfy { l.ids.contains($0) }
            Button { if has { store.dropFrom(l.id, ids) } else { store.addTo(l.id, ids) }; done() } label: { if has { Label(l.name, systemImage: "checkmark") } else { Text(l.name) } }
        }
        Button { store.ask = ListAsk(ids: ids); done() } label: { Label("새 리스트", systemImage: "plus") }
    }
}

struct WhoView: View {
    @EnvironmentObject var store: Store
    @State var name = ""
    @State var pin = ""
    @State var again = ""
    @State var fresh = false
    @State var note = ""
    @State var bring = true
    @State var busy = false
    /// 본인 확인을 마치고 새 비밀번호를 정하는 계정
    @State var renewing: String?
    private var mineHere: String? { store.find(name).flatMap { store.usedHere($0) && store.pins[$0] != nil ? $0 : nil } }
    @FocusState var at: String?
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("이름", text: $name).focused($at, equals: "name").autocorrectionDisabled().textInputAutocapitalization(.never).accessibilityIdentifier("login.name")
                    code("비밀번호 숫자 4자리", $pin).focused($at, equals: "pin").accessibilityIdentifier("login.pin")
                    if fresh { code("비밀번호 한 번 더", $again).focused($at, equals: "again").accessibilityIdentifier("login.again") }
                } footer: {
                    if note.isEmpty { Text("처음이면 사용할 이름과 비밀번호를 정하세요. 이름은 팀원에게 보이며 별명도 괜찮습니다.") } else { Text(note).foregroundStyle(fresh ? Color.blue : Color.red) }
                }
                if fresh, renewing == nil, let old = store.legacy { Section { Toggle("이 기기의 동선 \(old.count)곳 가져오기", isOn: $bring) } }
                Section {
                    Button { Task { await start() } } label: {
                        HStack { Spacer(); if busy || store.lastSync == nil { ProgressView() } else { Text(renewing != nil ? "새 비밀번호로 시작" : fresh ? "새로 시작" : "시작").fontWeight(.semibold) }; Spacer() }
                    }.disabled(busy || store.lastSync == nil || norm(name).isEmpty || pin.count < 4 || (fresh && again.count < 4)).accessibilityIdentifier("login.go")
                }
                if let id = mineHere, renewing == nil {
                    Section { Button("비밀번호를 잊었어요") { Task { await forgot(id) } }.frame(maxWidth: .infinity).accessibilityIdentifier("login.forgot") }
                }
            }
            .navigationTitle("CES 동선")
            .onChange(of: name) { fresh = false; again = ""; note = ""; renewing = nil }
        }
    }
    private func code(_ t: String, _ b: Binding<String>) -> some View {
        SecureField(t, text: Binding(get: { b.wrappedValue }, set: { b.wrappedValue = String($0.filter { $0.isASCII && $0.isNumber }.prefix(4)) })).keyboardType(.numberPad).textContentType(.oneTimeCode)
    }
    private func move(_ f: String) { Task { try? await Task.sleep(for: .seconds(0.3)); at = f } }
    /// 폰 주인인지 Face ID나 폰 암호로 확인. 폰에 암호가 없으면 바로
    private func forgot(_ id: String) async {
        let c = LAContext()
        if !UserDefaults.standard.bool(forKey: "readonly"), c.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) {
            guard (try? await c.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "비밀번호를 새로 정합니다")) == true else { return }
        }
        renewing = id; fresh = true; pin = ""; again = ""; move("pin"); note = "새 비밀번호를 두 번 입력하세요. 동선은 그대로입니다."
    }
    private func start() async {
        if let id = renewing {
            if again == pin { store.renew(id, pin) } else { again = ""; move("again"); note = "두 번호가 다릅니다. 다시 입력하세요." }
            return
        }
        busy = true; await store.sync(); busy = false
        guard store.online else { note = "인터넷 연결을 확인하세요."; return }
        let id = store.find(name)
        if let id, store.pins[id] != nil {
            if !store.login(id, pin, bring: false) { fresh = false; pin = ""; again = ""; move("pin"); note = "비밀번호가 맞지 않습니다. 처음이라면 이미 있는 이름이니 다른 이름을 쓰세요. " + (store.usedHere(id) ? "잊었다면 아래에서 새로 정하세요." : "잊었다면 전에 쓰던 폰에서 새로 정하거나 팀원 누구나 설정에서 초기화할 수 있습니다.") }
        } else if !fresh {
            fresh = true; move("again"); note = id == nil ? "처음 사용하는 이름입니다. 비밀번호를 한 번 더 입력하면 새로 만들어집니다." : "비밀번호가 초기화된 이름입니다. 새 비밀번호를 한 번 더 입력하세요."
        } else if again != pin { again = ""; move("again"); note = "두 번호가 다릅니다. 다시 입력하세요." } else { _ = store.login(id ?? Store.clean(name), pin, bring: bring) }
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
        ForEach([("전략", "s"), ("투자", "i"), ("TES", "t")], id: \.1) { l, k in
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
    /// 하루 일정에서 고를 때는 오전·오후도 바꿀 수 있음
    var day: String?
    /// 내 리스트에서 고를 때는 빼기가 그 리스트에서 빼기
    var mine: String?
    var body: some View {
        let seen = !picked.isEmpty && picked.allSatisfy { store.isSeen($0) }
        let inRoute = picked.contains { store.dayOf($0) != nil }
        HStack(spacing: 0) {
            Menu {
                ForEach(boothDays + ["pool"], id: \.self) { d in Button(dayName(d)) { go(d) } }
            } label: { face("날짜", "calendar") }.menuOrder(.fixed).accessibilityIdentifier("bulk.day")
            if let d = day {
                Menu { Button("오전으로") { run { store.setHalf(d, $0, "a") } }; Button("오후로") { run { store.setHalf(d, $0, "p") } } } label: { face("오전·오후", "clock") }.menuOrder(.fixed).accessibilityIdentifier("bulk.half")
            }
            if let k = list {
                Menu { ForEach(["상", "중", "하"], id: \.self) { g in Button(g) { run { store.setGrade(k, $0, g) } } } } label: { face("우선순위", "flag") }.menuOrder(.fixed).accessibilityIdentifier("bulk.grade")
            }
            Menu { ListItems(ids: visible.filter(picked.contains) + picked.subtracting(visible)) { picked = []; withAnimation { selecting = false } } } label: { face("리스트", "text.badge.plus") }.menuOrder(.fixed).accessibilityIdentifier("bulk.list")
            Button { run { store.mark($0, !seen) } } label: { face(seen ? "완료 취소" : "방문완료", "checkmark.circle") }.accessibilityIdentifier("bulk.seen")
            if let m = mine { Button { run { store.dropFrom(m, $0) } } label: { face("빼기", "minus.circle") }.tint(.red).accessibilityIdentifier("bulk.drop") }
            else { Button { go(nil) } label: { face("동선에서 빼기", "minus.circle") }.tint(.red).disabled(!inRoute).accessibilityIdentifier("bulk.remove") }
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
