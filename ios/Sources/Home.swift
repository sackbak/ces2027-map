import SwiftUI

private struct Ring: View {
    let v: Double; let c: Color
    var body: some View {
        ZStack {
            Circle().stroke(c.opacity(0.18), lineWidth: 13)
            Circle().trim(from: 0, to: min(1, max(v, 0.004))).stroke(c, style: StrokeStyle(lineWidth: 13, lineCap: .round)).rotationEffect(.degrees(-90))
        }.animation(.easeOut(duration: 0.6), value: v)
    }
}

struct SummaryView: View {
    @EnvironmentObject var store: Store
    @State var settings = false
    @State var go: MapGo?
    @State var picking = false

    // MARK: 라스베이거스 날짜 기준
    private var vegas: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "America/Los_Angeles") ?? .current; return c }
    private var dayGap: Int {
        guard let open = vegas.date(from: DateComponents(year: 2027, month: 1, day: 6)) else { return 0 }
        return vegas.dateComponents([.day], from: vegas.startOfDay(for: Date()), to: open).day ?? 0
    }
    private var dday: String { dayGap > 0 ? "D-\(dayGap)" : dayGap > -4 ? "\(1 - dayGap)일차" : "종료" }
    private var todayKey: String { "d\(6 - dayGap)" }
    private var nextMeeting: Meeting? {
        let t = vegas.dateComponents([.hour, .minute], from: Date()), now = 6 - dayGap
        return store.myMeetings.first { m in
            guard let d = Int(m.d.dropFirst()) else { return false }
            return d > now || (d == now && minutes(m.e.isEmpty ? m.s : m.e) >= Double((t.hour ?? 0) * 60 + (t.minute ?? 0)))
        }
    }
    private var nextStop: (String, Stop)? {
        let days = store.routeDays.filter { $0 >= todayKey || dayGap > 0 } + store.routeDays
        for d in days { if let s = store.route.days[d]?.first(where: { !store.isSeen($0.id) }) { return (d, s) } }
        return nil
    }
    private func done(_ d: String) -> Int { (store.route.days[d] ?? []).filter { store.isSeen($0.id) }.count }
    private func total(_ d: String) -> Int { store.route.days[d]?.count ?? 0 }

    // MARK: 부품
    private func card<V: View>(@ViewBuilder _ v: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 10) { v() }.padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous)).contentShape(Rectangle())
    }
    private func title(_ t: String, _ icon: String, _ c: Color = .blue, go: Bool = true) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon).foregroundStyle(c); Text(t).foregroundStyle(Color.primary)
            Spacer(minLength: 0)
            if go { Image(systemName: "chevron.right").font(.caption2.weight(.bold)).foregroundStyle(Color(.tertiaryLabel)) }
        }.font(.subheadline.weight(.semibold))
    }
    private func big(_ s: String, _ size: CGFloat = 32) -> some View { Text(s).font(.system(size: size, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(Color.primary) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    hero
                    HStack(spacing: 12) { stopCard; meetCard }.fixedSize(horizontal: false, vertical: true)
                    if !store.notes.isEmpty { noteCard }
                    HStack(spacing: 12) { listCard("s", "전략", .strategy); listCard("i", "투자", .invest) }.fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 12) { listCard("t", "TES", .tes); pickCard }.fixedSize(horizontal: false, vertical: true)
                    fields
                    zones
                    nations
                }.padding(.horizontal, 16).padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("요약")
            .toolbar { Button { settings = true } label: { Image(systemName: "gearshape") } }
            .refreshable { await store.sync() }
            .navigationDestination(item: $go) { MapScreen(go: $0) }
            .sheet(isPresented: $settings) { SettingsView() }
            .sheet(isPresented: $picking) { PickView() }
        }
    }

    // MARK: 카드
    private var hero: some View {
        Button { go = MapGo() } label: {
            card {
                HStack(spacing: 22) {
                    ZStack {
                        Ring(v: Double(done("d6")) / Double(max(total("d6"), 1)), c: dayColor("d6"))
                        Ring(v: Double(done("d7")) / Double(max(total("d7"), 1)), c: dayColor("d7")).padding(16)
                        big(dday, 21)
                    }.frame(width: 128, height: 128).padding(7)
                    VStack(alignment: .leading, spacing: 9) {
                        Text(store.nm(store.who)).font(.subheadline.weight(.bold)).foregroundStyle(Color.primary)
                        ForEach(boothDays, id: \.self) { d in
                            VStack(alignment: .leading, spacing: 0) {
                                Text("\(dayLabel(d)) \(dayWeek(d)) 방문").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                                HStack(alignment: .firstTextBaseline, spacing: 1) {
                                    Text("\(done(d))").font(.system(size: 27, weight: .bold, design: .rounded))
                                    Text("/\(total(d))곳").font(.system(size: 17, weight: .semibold, design: .rounded)).opacity(0.75)
                                }.monospacedDigit().foregroundStyle(dayColor(d))
                            }
                        }
                        Text("미정 \(store.route.pool.count)곳").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
            }
        }.buttonStyle(.plain).accessibilityIdentifier("home.hero")
    }
    private var stopCard: some View {
        Button {
            go = MapGo(id: nextStop?.1.id)
        } label: {
            card {
                title("다음 방문", "mappin.and.ellipse")
                if let (d, s) = nextStop {
                    Text(s.n).font(.headline).foregroundStyle(Color.primary).lineLimit(2).multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Text(dayLabel(d) + " · " + store.place(store.ex(s.n))).font(.caption).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.leading)
                    if dayGap <= 0 { Color.clear.frame(height: 32) }
                } else { Text("담은 곳 없음").font(.subheadline).foregroundStyle(.secondary) }
            }
        }.buttonStyle(.plain).accessibilityIdentifier("home.next")
        .overlay(alignment: .bottom) {
            if dayGap <= 0, let n = nextStop {
                Button { store.mark([n.1.id], true) } label: { Label("방문완료", systemImage: "checkmark").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).padding(.vertical, 7).background(Color.blue.opacity(0.12), in: Capsule()).contentShape(Capsule()) }
                    .buttonStyle(.plain).foregroundStyle(.blue).padding(14)
            }
        }
    }
    private var meetCard: some View {
        Button { store.calDay = nextMeeting?.d; store.tab = .cal } label: {
            card {
                title("다음 미팅", "person.2.fill", .pink)
                if let m = nextMeeting {
                    HStack(alignment: .firstTextBaseline, spacing: 5) { Text(m.s).font(.system(size: 26, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(.pink); Text(dayLabel(m.d)).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary) }
                    Spacer(minLength: 0)
                    Text(m.title).font(.subheadline.weight(.medium)).foregroundStyle(Color.primary).lineLimit(1)
                    if !m.place.isEmpty { Text(m.place).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                } else { Text("예정된 미팅 없음").font(.subheadline).foregroundStyle(.secondary) }
            }
        }.buttonStyle(.plain).accessibilityIdentifier("home.meeting")
    }
    private var noteCard: some View {
        let ids = store.noteIDs
        return NavigationLink { NotesView() } label: {
            card {
                title("메모 \(ids.count)", "note.text")
                if let i = ids.first {
                    Text(store.ex(i).name).font(.subheadline.weight(.medium)).foregroundStyle(Color.primary).lineLimit(1)
                    Text(store.notes[i]?.text ?? "").font(.caption).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.leading)
                }
            }
        }.buttonStyle(.plain).accessibilityIdentifier("home.notes")
    }
    private func listCard(_ k: String, _ name: String, _ f: Filter) -> some View {
        let g = store.data.ex.filter { store.onList(k, $0) }
        let parts: [(String, Int, Color)] = [("상", Color.blue), ("중", Color.blue.opacity(0.5)), ("하", Color.blue.opacity(0.2))].map { p in (p.0, g.filter { store.info($0)[k] == p.0 }.count, p.1) }
        let sum = max(parts.reduce(0) { $0 + $1.1 }, 1)
        return NavigationLink { CompanyList(title: name + " 리스트", big: false, initial: f) } label: {
            card {
                title(name + " 리스트", k == "s" ? "star.fill" : k == "i" ? "chart.line.uptrend.xyaxis" : "shippingbox.fill")
                HStack(alignment: .firstTextBaseline, spacing: 2) { big("\(g.count)"); Text("곳").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary) }
                GeometryReader { r in
                    HStack(spacing: 2) { ForEach(parts, id: \.0) { p in if p.1 > 0 { Rectangle().fill(p.2).frame(width: max(3, (r.size.width - 4) * CGFloat(p.1) / CGFloat(sum))) } } }
                }.frame(height: 7).clipShape(Capsule())
                Text(parts.map { "\($0.0) \($0.1)" }.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary).monospacedDigit()
            }
        }.buttonStyle(.plain).accessibilityIdentifier("home." + k)
    }
    private var pickCard: some View {
        Button { picking = true } label: {
            card {
                title("리스트에서 담기", "checklist")
                Text("전략·투자·TES·공통을 골라 한 번에 담고, 순서까지 추천받기").font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
        }.buttonStyle(.plain).accessibilityIdentifier("home.pick")
    }
    private var fields: some View {
        let num = Dictionary(grouping: store.data.ex.compactMap { store.info($0)["f"] }, by: { $0 }).mapValues(\.count)
        return card {
            NavigationLink { CompanyList(title: "빅테크·대기업", big: true) } label: { title("빅테크·대기업", "building.2.fill").contentShape(Rectangle()) }.buttonStyle(.plain)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(fieldOrder, id: \.self) { f in
                    NavigationLink { CompanyList(title: f, big: true, initial: .field(f)) } label: {
                        HStack(spacing: 4) {
                            Text(f).font(.footnote.weight(.medium)).foregroundStyle(Color.primary).lineLimit(1).minimumScaleFactor(0.7)
                            Spacer(minLength: 0)
                            Text("\(num[f] ?? 0)").font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(.blue)
                        }.padding(.horizontal, 11).padding(.vertical, 10).background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }.buttonStyle(.plain)
                }
            }
        }
    }
    private func bar(_ label: String, _ n: Int, _ total: Int, _ c: Color) -> some View {
        HStack(spacing: 10) {
            Text(label).foregroundStyle(Color.primary).frame(width: 104, alignment: .leading).lineLimit(1)
            GeometryReader { g in Capsule().fill(c.opacity(0.14)).overlay(alignment: .leading) { Capsule().fill(c).frame(width: max(8, g.size.width * Double(n) / Double(max(total, 1)))) } }.frame(height: 8)
            Text("\(n)").font(.system(.subheadline, design: .rounded).weight(.semibold)).monospacedDigit().foregroundStyle(.secondary).frame(width: 46, alignment: .trailing)
        }.font(.subheadline).padding(.vertical, 4).contentShape(Rectangle())
    }
    private var zones: some View {
        let z = Dictionary(grouping: store.data.ex, by: \.zone).mapValues(\.count), show = ["LW", "LN", "LC", "LS", "VE", "FO"]
        let most = show.compactMap { z[$0] }.max() ?? 1
        return card {
            title("전시장별 기업", "map.fill", go: false)
            VStack(spacing: 2) { ForEach(show, id: \.self) { k in NavigationLink { CompanyList(title: zoneNames[k] ?? k, big: false, initial: .zone(k)) } label: { bar(zoneNames[k] ?? k, z[k] ?? 0, most, .blue) }.buttonStyle(.plain) } }
        }
    }
    private var nations: some View {
        let n = Array(Dictionary(grouping: store.data.ex, by: \.country).mapValues(\.count).sorted { $0.value > $1.value }.prefix(6))
        return card {
            title("국가별 기업", "globe.asia.australia.fill", go: false)
            VStack(spacing: 2) { ForEach(n, id: \.key) { k, v in NavigationLink { CompanyList(title: countryKR[k] ?? k, big: false, initial: .country(k)) } label: { bar(countryKR[k] ?? k, v, n.first?.value ?? 1, .blue) }.buttonStyle(.plain) } }
        }
    }
}
