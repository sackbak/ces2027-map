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
            NavigationStack { CompanyList(title: "빅테크", big: true) }.tabItem { Label("빅테크", systemImage: "building.2") }.tag(Tab.big)
            ScheduleView().tabItem { Label("일정", systemImage: "calendar") }.tag(Tab.cal)
            MapScreen().tabItem { Label("지도", systemImage: "map") }.tag(Tab.map)
        }
        .overlay(alignment: .bottom) {
            if !store.toast.isEmpty {
                HStack(spacing: 14) {
                    Text(store.toast).lineLimit(1)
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
    private var prompt: String { !fresh ? "비번 4자리" : first.isEmpty ? "쓸 비번 4자리를 만들어줘" : "한 번 더 눌러줘" }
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
                } footer: { Text("동선은 각자 따로야. 서로 어디 가는지는 일정의 '팀'에서 볼 수 있어.") }
                if !pick.isEmpty {
                    if store.lastSync == nil {
                        Section { HStack(spacing: 10) { ProgressView(); Text("연결 중. 처음 한 번은 인터넷이 필요해.").foregroundStyle(.secondary) } }
                    } else {
                        Section {
                            VStack(spacing: 14) {
                                Text(prompt).font(.subheadline.weight(.semibold))
                                HStack(spacing: 18) { ForEach(0..<4, id: \.self) { i in Circle().fill(i < pin.count ? Color.blue : Color(.systemGray4)).frame(width: 15, height: 15) } }
                                if !note.isEmpty { Text(note).font(.footnote).foregroundStyle(.red) }
                            }
                            .frame(maxWidth: .infinity).padding(.vertical, 12).contentShape(Rectangle()).onTapGesture { typing = true }
                            .background { TextField("", text: $pin).keyboardType(.numberPad).textContentType(.oneTimeCode).focused($typing).opacity(0.02).accessibilityIdentifier("pin") }
                        } footer: { if fresh { Text("처음 만든 비번을 계속 써. 이 폰에선 다시 안 물어봐. 폰 잠금이나 카드 비번이랑 다른 걸로 해줘.") } }
                        if let old = store.legacy { Section { Toggle("이 폰에 담아둔 \(old.count)곳 가져오기", isOn: $bring) } }
                    }
                }
            }
            .navigationTitle("누가 쓰는 거야?")
            .onChange(of: pin) { typed() }
        }
    }
    private func typed() {
        let d = String(pin.filter { $0.isASCII && $0.isNumber }.prefix(4))
        if d != pin { pin = d; return }
        if !d.isEmpty { note = "" }
        guard d.count == 4 else { return }
        if fresh && first.isEmpty { first = d; pin = ""; return }
        if fresh && first != d { first = ""; pin = ""; note = "두 번이 달라. 처음부터 다시 만들어줘."; return }
        if !store.login(pick, d, bring: bring) { pin = ""; note = "비번이 달라." }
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
struct PriorityTags: View {
    @EnvironmentObject var store: Store
    let e: Exhibitor
    var body: some View {
        let t = store.info(e)
        ForEach([("전략", "s"), ("투자", "i")], id: \.1) { l, k in
            if let v = t[k], !v.isEmpty {
                let c: Color = v == "상" ? .red : v == "중" ? .orange : .gray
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
            .buttonStyle(.plain).accessibilityLabel("다녀옴").accessibilityValue(on ? "체크됨" : "안 됨").accessibilityIdentifier("seen." + id)
    }
}
/// 여러 개 골라서 한 번에 담기·빼기·체크
struct BulkBar: View {
    @EnvironmentObject var store: Store
    @Binding var picked: Set<String>
    @Binding var selecting: Bool
    var visible: [String]
    @State var ask: (() -> Void)?
    private var ids: [String] { visible.filter(picked.contains) + picked.subtracting(visible) }
    private var every: Bool { !visible.isEmpty && visible.allSatisfy(picked.contains) }
    var body: some View {
        let seen = picked.filter { store.isSeen($0) }.count
        VStack(spacing: 10) {
            HStack {
                Text(picked.isEmpty ? "기업을 눌러서 골라줘" : "\(picked.count)곳 선택").font(.subheadline.weight(.semibold))
                Spacer()
                Button(every ? "전체 해제" : "전체 선택") { picked = every ? [] : Set(visible) }.font(.subheadline)
            }
            HStack(spacing: 8) {
                Button { let a = ids; run { store.mark(a, true) } } label: { Label("다녀옴", systemImage: "checkmark").frame(maxWidth: .infinity) }.tint(.green).disabled(seen == picked.count).accessibilityIdentifier("bulk.seen")
                Button { let a = ids; run { store.mark(a, false) } } label: { Text("체크 해제").frame(maxWidth: .infinity) }.tint(.gray).disabled(seen == 0).accessibilityIdentifier("bulk.unseen")
            }.buttonStyle(.bordered).font(.subheadline.weight(.semibold))
            HStack(spacing: 8) {
                ForEach(boothDays + ["pool"], id: \.self) { d in Button { go(d) } label: { Text(dayLabel(d)).frame(maxWidth: .infinity) }.tint(dayColor(d)) }
                Button(role: .destructive) { go(nil) } label: { Text("빼기").frame(maxWidth: .infinity) }
            }.buttonStyle(.bordered).font(.subheadline.weight(.semibold)).disabled(picked.isEmpty)
        }
        .padding(14).background(.regularMaterial)
        .onAppear { store.toast = ""; store.undo = nil }
        .confirmationDialog("\(picked.count)곳을 한 번에 바꿀까?", isPresented: Binding(get: { ask != nil }, set: { if !$0 { ask = nil } }), titleVisibility: .visible) { Button("바꾸기") { ask?() } }
    }
    private func go(_ d: String?) { let a = ids; run { store.assign(a, to: d) } }
    /// 너무 많을 때만 한 번 묻고, 끝나면 선택 모드도 닫음
    private func run(_ f: @escaping () -> Void) {
        let all = { f(); picked = []; withAnimation { selecting = false } }
        if picked.count > 30 { ask = all } else { all() }
    }
}
