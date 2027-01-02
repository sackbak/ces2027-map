import SwiftUI

/// 쓰다 멈추면 저장. 화면을 닫거나 앱을 나갈 때도 저장
struct NoteField: View {
    @EnvironmentObject var store: Store
    @Environment(\.scenePhase) var phase
    let id: String
    var least = 2
    var auto = false
    @State var text = ""
    /// 마지막으로 저장된 글. 다르면 아직 저장 안 된 것
    @State var base = ""
    @State var wait: Task<Void, Never>?
    @FocusState var typing: Bool
    var body: some View {
        TextField("만난 사람, 들은 내용, 후속 할 일", text: $text, axis: .vertical).lineLimit(least...14).focused($typing).accessibilityIdentifier("note.text")
            .onAppear {
                if text == base { base = store.notes[id]?.text ?? ""; text = base }
                if auto { Task { try? await Task.sleep(for: .seconds(0.4)); typing = true } }
            }
            .onChange(of: text) {
                guard text != base else { return }
                wait?.cancel()
                wait = Task { try? await Task.sleep(for: .seconds(0.6)); if !Task.isCancelled { save() } }
            }
            .onDisappear { save() }
            .onChange(of: phase) { _, p in if p != .active { save() } }
    }
    private func save() {
        wait?.cancel()
        guard text != base else { return }
        base = text; store.setNote(id, text)
    }
}

/// 지도에서 바로 쓰는 메모
struct NoteSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    let e: Exhibitor
    var body: some View {
        NavigationStack {
            Form { Section { NoteField(id: e.id, least: 5, auto: true) } footer: { Text("이 기기에만 저장되며 팀원에게 보이지 않습니다.") } }
                .navigationTitle(e.name).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("완료") { dismiss() }.accessibilityIdentifier("note.done") } }
        }.presentationDetents([.medium, .large])
    }
}

/// 메모가 있는 기업 표시
struct NoteMark: View {
    @EnvironmentObject var store: Store
    let id: String
    var body: some View {
        if store.notes[id] != nil { Image(systemName: "note.text").font(.caption).foregroundStyle(.blue).accessibilityLabel("메모 있음").accessibilityIdentifier("noted." + id) }
    }
}

/// 메모 모아보기. 한 번에 복사
struct NotesView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        let ids = store.noteIDs
        List {
            Section {
                ForEach(ids, id: \.self) { i in
                    NavigationLink { CompanyDetail(e: store.ex(i)) } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(store.ex(i).name).font(.headline).lineLimit(1)
                            Text(store.notes[i]?.text ?? "").font(.subheadline).lineLimit(6)
                            Text(store.place(store.ex(i))).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }.padding(.vertical, 2)
                    }
                    .swipeActions { Button("삭제", role: .destructive) { store.dropNote(i) } }
                    .contextMenu { Button("복사") { copy([i]) } }
                }
            } footer: { if !ids.isEmpty { Text("이 기기에만 저장됩니다. 앱을 삭제하면 메모도 사라집니다.") } }
        }
        .overlay { if ids.isEmpty { ContentUnavailableView("메모 없음", systemImage: "note.text") } }
        .navigationTitle("메모").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("전체 복사") { copy(ids) }.disabled(ids.isEmpty).accessibilityIdentifier("notes.copy") } }
    }
    private func copy(_ ids: [String]) { UIPasteboard.general.string = store.noteCopy(ids); store.say("메모 \(ids.count)개를 복사했습니다") }
}
