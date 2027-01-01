import SwiftUI
import EventKit

struct CalItem: Identifiable { let id, title, place, notes: String; let start, end: Date; let free: Bool }

/// 아이폰 캘린더에 넣기. 구글 계정이 연결돼 있으면 구글 캘린더로도 올라감
@MainActor final class CalendarLink: ObservableObject {
    private let ek = EKEventStore()
    /// nil이면 아직 묻는 중
    @Published var allowed: Bool?
    @Published var cals: [EKCalendar] = []
    @Published var pick = ""
    @Published var sent = 0
    @Published var error = ""
    var hasGoogle: Bool { cals.contains { isGoogle($0) } }
    private func isGoogle(_ c: EKCalendar) -> Bool {
        let s = ((c.source?.title ?? "") + " " + c.title).lowercased()
        return s.contains("gmail") || s.contains("google") || s.contains("구글")
    }
    func name(_ c: EKCalendar) -> String {
        let s = c.source?.title ?? ""
        return s.isEmpty || c.title == s ? c.title : c.title + " (" + s + ")"
    }
    func open(_ mark: String) async {
        if EKEventStore.authorizationStatus(for: .event) == .fullAccess { allowed = true } else { allowed = (try? await ek.requestFullAccessToEvents()) ?? false }
        load(mark)
    }
    func load(_ mark: String) {
        guard allowed == true else { return }
        ek.refreshSourcesIfNecessary()
        let all = ek.calendars(for: .event).filter { $0.allowsContentModifications }.sorted { name($0) < name($1) }
        cals = all.filter { isGoogle($0) } + all.filter { !isGoogle($0) }
        if !cals.contains(where: { $0.calendarIdentifier == pick }) {
            let last = UserDefaults.standard.string(forKey: "calPick") ?? ""
            let best = cals.first { $0.calendarIdentifier == last } ?? cals.first { isGoogle($0) } ?? ek.defaultCalendarForNewEvents ?? cals.first
            pick = best?.calendarIdentifier ?? ""
        }
        sent = mine(mark).count
    }
    /// 이 앱이 이 계정으로 넣은 일정만. 다른 일정은 안 건드림
    private func mine(_ mark: String) -> [EKEvent] {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "America/Los_Angeles") ?? .current
        guard !cals.isEmpty, let a = c.date(from: DateComponents(year: 2027, month: 1, day: 3)), let b = c.date(from: DateComponents(year: 2027, month: 1, day: 10)) else { return [] }
        return ek.events(matching: ek.predicateForEvents(withStart: a, end: b, calendars: cals)).filter { ($0.notes ?? "").hasSuffix(mark) }
    }
    /// 전에 넣은 것을 지우고 새로 넣음. 비우면 지우기만
    func send(_ items: [CalItem], _ mark: String) -> Bool {
        error = ""
        guard let cal = cals.first(where: { $0.calendarIdentifier == pick }) else { error = "캘린더를 선택하세요."; return false }
        do {
            for e in mine(mark) { try ek.remove(e, span: .thisEvent, commit: false) }
            for i in items {
                let e = EKEvent(eventStore: ek)
                e.calendar = cal; e.title = i.title; e.startDate = i.start; e.endDate = i.end
                e.timeZone = TimeZone(identifier: "America/Los_Angeles")
                e.location = i.place.isEmpty ? nil : i.place
                e.notes = (i.notes.isEmpty ? "" : i.notes + "\n\n") + mark
                if i.free && cal.supportedEventAvailabilities.contains(.free) { e.availability = .free }
                try ek.save(e, span: .thisEvent, commit: false)
            }
            try ek.commit()
            UserDefaults.standard.set(pick, forKey: "calPick")
        } catch let x { ek.reset(); load(mark); error = "저장하지 못했습니다. " + x.localizedDescription; return false }
        sent = mine(mark).count
        return true
    }
}

struct CalendarSend: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @Environment(\.scenePhase) var phase
    @StateObject private var link = CalendarLink()
    @State private var done = ""
    private var mark: String { "CES 동선 앱에서 보냄 · " + store.who }
    private func when(_ i: CalItem) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "ko_KR"); f.timeZone = TimeZone(identifier: "America/Los_Angeles"); f.dateFormat = "M/d HH:mm"
        let a = f.string(from: i.start); f.dateFormat = "HH:mm"; return a + "–" + f.string(from: i.end)
    }
    var body: some View {
        let items = store.calItems()
        NavigationStack {
            Form {
                if link.allowed == false { denied } else if link.allowed == nil { HStack { Spacer(); ProgressView(); Spacer() } } else {
                    Section {
                        Picker("캘린더", selection: $link.pick) { ForEach(link.cals, id: \.calendarIdentifier) { c in Text(link.name(c)).tag(c.calendarIdentifier) } }
                    } footer: { if !link.hasGoogle { Text("구글 캘린더가 안 보이면 아이폰 설정의 캘린더 계정에서 구글을 추가하고 캘린더를 켜세요.") } }
                    buttons(items)
                    Section("보낼 일정 \(items.count)") {
                        if items.isEmpty { Text("보낼 일정이 없습니다").foregroundStyle(.secondary) }
                        ForEach(items) { i in VStack(alignment: .leading, spacing: 3) { Text(i.title); Text(when(i)).font(.caption).monospacedDigit().foregroundStyle(.secondary) } }
                    }
                }
            }
            .navigationTitle("캘린더로 보내기").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("완료") { dismiss() } } }
            .task { await link.open(mark) }
            .onChange(of: phase) { _, p in if p == .active && link.allowed != nil { Task { await link.open(mark) } } }
        }
    }
    private var denied: some View {
        Section {
            Button("설정 열기") { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }
        } footer: { Text("캘린더 접근이 꺼져 있습니다. 설정에서 캘린더를 전체 접근으로 바꾸세요.") }
    }
    private func buttons(_ items: [CalItem]) -> some View {
        Section {
            Button { done = link.send(items, mark) ? "\(items.count)개를 보냈습니다" : "" } label: { Text(link.sent > 0 ? "다시 보내기" : "보내기").fontWeight(.semibold).frame(maxWidth: .infinity) }
                .disabled(items.isEmpty || link.pick.isEmpty).accessibilityIdentifier("cal.send")
            if link.sent > 0 {
                Button(role: .destructive) { done = link.send([], mark) ? "지웠습니다" : "" } label: { Text("보낸 일정 지우기").frame(maxWidth: .infinity) }.accessibilityIdentifier("cal.clear")
            }
        } footer: {
            if !link.error.isEmpty { Text(link.error).foregroundStyle(.red) }
            else if !done.isEmpty { Text(done).foregroundStyle(.blue) }
            else if link.sent > 0 { Text("캘린더에 \(link.sent)개가 있습니다. 일정이 바뀌었으면 다시 보내세요. 전에 보낸 것은 새 내용으로 바뀝니다.") }
        }
    }
}
