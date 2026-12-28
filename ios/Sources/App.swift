import SwiftUI

@main struct CESRouteApp: App {
    @StateObject private var store = Store()
    var body: some Scene {
        WindowGroup { RootView().environmentObject(store).environment(\.locale, Locale(identifier: "ko_KR")).task { await store.start() } }
    }
}

struct RootView: View {
    @EnvironmentObject var store: Store
    @Environment(\.scenePhase) private var phase
    var body: some View {
        TabView(selection: $store.tab) {
            SummaryView().tabItem { Label("요약", systemImage: "square.grid.2x2") }.tag(Tab.sum)
            NavigationStack { CompanyList(title: "기업", big: false) }.tabItem { Label("기업", systemImage: "magnifyingglass") }.tag(Tab.find)
            NavigationStack { CompanyList(title: "빅테크", big: true) }.tabItem { Label("빅테크", systemImage: "building.2") }.tag(Tab.big)
            ScheduleView().tabItem { Label("일정", systemImage: "calendar") }.tag(Tab.cal)
            MapScreen().tabItem { Label("지도", systemImage: "map") }.tag(Tab.map)
        }
        .overlay(alignment: .top) {
            if !store.toast.isEmpty {
                Text(store.toast).font(.subheadline.weight(.semibold)).padding(.horizontal, 18).padding(.vertical, 11)
                    .background(.regularMaterial, in: Capsule()).shadow(color: .black.opacity(0.12), radius: 10, y: 3).padding(.top, 6)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.snappy, value: store.toast)
        .sheet(isPresented: Binding(get: { store.who.isEmpty }, set: { _ in })) { WhoView().interactiveDismissDisabled() }
        .onChange(of: phase) { _, p in if p == .active { Task { await store.sync() } } }
    }
}

struct WhoView: View {
    @EnvironmentObject var store: Store
    @State private var name = ""
    var body: some View {
        NavigationStack {
            Form {
                Section { ForEach(["강석빈", "차민정"], id: \.self) { n in Button(n) { store.setWho(n) }.foregroundStyle(.primary) } }
                    footer: { Text("동선은 이름별로 저장돼. 웹에서 쓰던 이름을 고르면 그대로 이어져.") }
                Section { TextField("다른 이름", text: $name); Button("시작") { store.setWho(name.trimmingCharacters(in: .whitespaces)) }.disabled(name.trimmingCharacters(in: .whitespaces).isEmpty) }
            }.navigationTitle("누가 쓰는 거야?")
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
/// 여러 개 골라서 한 번에 담기·빼기
struct BulkBar: View {
    @EnvironmentObject var store: Store
    @Binding var picked: Set<String>
    var visible: [String]
    @State private var confirm = false
    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text(picked.isEmpty ? "기업을 눌러서 골라줘" : "\(picked.count)곳 선택").font(.subheadline.weight(.semibold))
                Spacer()
                Button(picked.count == visible.count && !visible.isEmpty ? "전체 해제" : "전체 선택") { picked = picked.count == visible.count ? [] : Set(visible) }.font(.subheadline)
            }
            HStack(spacing: 8) {
                ForEach(dayKeys + ["pool"], id: \.self) { d in Button(dayLabel(d)) { go(d) }.tint(dayColor(d)) }
                Button("빼기", role: .destructive) { confirm = true }
            }.buttonStyle(.bordered).font(.subheadline.weight(.semibold)).disabled(picked.isEmpty)
        }
        .padding(14).background(.regularMaterial)
        .confirmationDialog("\(picked.count)곳을 내 동선에서 뺄까? 팀 리스트는 그대로야.", isPresented: $confirm, titleVisibility: .visible) { Button("빼기", role: .destructive) { go(nil) } }
    }
    private func go(_ d: String?) { store.assign(visible.filter(picked.contains) + picked.subtracting(visible), to: d); picked = [] }
}
