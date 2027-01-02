import SwiftUI

struct Venue {
    let id, name: String
    /// 건물마다 층 도면
    let builds: [(String, [String])]
    var halls: [String] { builds.flatMap { $0.1 } }
}
let venues: [Venue] = [
    Venue(id: "LV", name: "LVCC", builds: [("웨스트", ["NN", "EE", "RR"]), ("노스", ["A", "E"]), ("센트럴", ["B"]), ("사우스", ["D", "C"]), ("플라자", ["L"])]),
    Venue(id: "VE", name: "베네시안", builds: [("베네시안", ["M", "X", "H", "Y", "J", "K", "U"])]),
    Venue(id: "FO", name: "퐁텐블로", builds: [("퐁텐블로", ["F", "FF", "FFF", "AAA", "G", "O"])]),
    Venue(id: "WY", name: "윈·앙코르", builds: [("윈", ["PP", "QQ"]), ("앙코르", ["W"]), ("스위트", ["P"])]),
    Venue(id: "AR", name: "ARIA", builds: [("이스트", ["GG", "Z", "CC", "DD"]), ("웨스트", ["UU", "SS", "II"]), ("스위트", ["AA"])]),
    Venue(id: "VD", name: "Vdara", builds: [("회의실", ["JJ"]), ("스위트", ["BB"])]),
    Venue(id: "CO", name: "코스모폴리탄", builds: [("회의실", ["YY"]), ("스위트", ["ZZ"])]),
    Venue(id: "BE", name: "벨라지오", builds: [("스위트", ["MM"])]),
    Venue(id: "WG", name: "웨스트게이트", builds: [("스위트", ["N"])]),
    Venue(id: "RW", name: "리조트월드", builds: [("스위트", ["TT"])])]
let hallNames: [String: String] = [
    "NN": "웨스트홀 1층", "EE": "웨스트홀 2층 회의실", "RR": "웨스트홀 3층 회의실", "A": "노스홀 1층", "E": "노스홀 2층 회의실", "B": "센트럴홀", "D": "사우스홀 1·2 (1층)", "C": "사우스홀 3 (2층)", "L": "센트럴 플라자",
    "M": "베네시안 1층 유레카파크", "X": "베네시안 2층 A–D홀", "H": "베네시안 3층", "Y": "베네시안 4층", "J": "베네시안 29·30층 스위트", "K": "베네시안 34·35층 스위트", "U": "베네시안 스위트 (방 번호 없음)",
    "F": "퐁텐블로 2층", "FF": "퐁텐블로 2M층", "FFF": "퐁텐블로 3층", "AAA": "퐁텐블로 4층 Foundry", "G": "퐁텐블로 6층", "O": "퐁텐블로 스위트 (방 번호 없음)",
    "PP": "윈 Lower Level (한 층 아래)", "QQ": "윈 Upper Level (카지노 층)", "W": "앙코르 회의실", "P": "윈·앙코르 스위트 (방 번호 없음)",
    "GG": "ARIA 이스트 Plaza Level", "Z": "ARIA 이스트 1층", "CC": "ARIA 이스트 2층", "DD": "ARIA 이스트 3층", "UU": "ARIA 웨스트 1층", "SS": "ARIA 웨스트 2층", "II": "ARIA 웨스트 3층", "AA": "ARIA 스위트 (방 번호 없음)",
    "JJ": "Vdara 회의실", "BB": "Vdara 스위트 (방 번호 없음)", "YY": "코스모폴리탄 회의실", "ZZ": "코스모폴리탄 스위트 (방 번호 없음)", "MM": "벨라지오 스위트 (방 번호 없음)", "N": "웨스트게이트 스위트 (방 번호 없음)", "TT": "리조트월드 스위트 (방 번호 없음)"]
/// 오른쪽 층 버튼 글자
let floorTabs: [String: String] = [
    "NN": "1F", "EE": "2F", "RR": "3F", "A": "1F", "E": "2F", "D": "1F", "C": "2F",
    "M": "1F", "X": "2F", "H": "3F", "Y": "4F", "J": "29F", "K": "34F", "U": "스위트", "F": "2F", "FF": "2M", "FFF": "3F", "AAA": "4F", "G": "6F", "O": "스위트",
    "PP": "Lower", "QQ": "Upper", "GG": "Plaza", "Z": "1F", "CC": "2F", "DD": "3F", "UU": "1F", "SS": "2F", "II": "3F"]
private func rgb(_ v: UInt) -> UIColor { UIColor(red: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1) }
private func col(_ l: UInt, _ d: UInt) -> Color { Color(UIColor { $0.userInterfaceStyle == .dark ? rgb(d) : rgb(l) }) }
private let cLand = col(0xE9ECF1, 0x111214), cFloor = col(0xFFFFFF, 0x1F2023), cWall = col(0xAEB6C2, 0x55595F), cBooth = col(0xD3DFF0, 0x36445A), cEmpty = col(0xF4F5F7, 0x27282B), cEmptyLine = col(0xE1E4E9, 0x34363A)
private let markIcons: [String: (String, Color)] = ["wc": ("figure.dress.line.vertical.figure", .indigo), "esc": ("arrow.up.right", .teal), "st": ("stairs", .teal), "ev": ("arrow.up.arrow.down", .teal), "food": ("fork.knife", .orange), "info": ("info", .blue), "aid": ("cross.fill", .red), "bus": ("bus.fill", .green), "rail": ("tram.fill", .green), "taxi": ("car.fill", .green)]

struct MapScreen: View {
    @EnvironmentObject var store: Store
    /// 다른 화면에서 넘어왔을 때. 위에 기본 뒤로 가기가 생기고 검색창은 없음
    var go: MapGo?
    @State var arrived = false
    private var bar: CGFloat { go == nil ? 0 : -45 }
    @StateObject var cam = MapCamera()
    @State var hall = UserDefaults.standard.string(forKey: "hall") ?? "NN"
    @State var day = boothDay()
    @State var sel: String?
    @State var spot: Loc?
    @State var panel: CGFloat = 0.4
    @State var panelStart: CGFloat?
    @State var query = ""
    @FocusState var typing: Bool
    @State var selecting = false
    @State var picked = Set<String>()
    @State var detail: Exhibitor?
    @State var picking = false
    @State var noting: Exhibitor?
    /// 일정에서 묶음을 눌러 막 들어온 참
    @State var landing = false
    /// 올리면 아래 목록이 누른 곳으로 이동
    @State var jump = 0
    @State var aim: String?
    /// 다른 사람 동선. 수정 안 됨
    @State var them: String?

    private var rt: RouteState { store.routeOf(them ?? store.who) }
    private func isSeen(_ id: String) -> Bool { store.seenBy(them ?? store.who, id) }

    private var venue: Venue { venues.first { $0.halls.contains(hall) } ?? venues[0] }
    private var build: [String] { venue.builds.first { $0.1.contains(hall) }?.1 ?? [hall] }
    /// 날짜 동선을 보는 중인지. 아니면 미정, 미팅, 내 리스트
    private var isDay: Bool { dayKeys.contains(day) }
    private var listID: String? { day.hasPrefix("L:") ? String(day.dropFirst(2)) : nil }
    private var myList: MyList? { listID.flatMap { l in store.lists.first { $0.id == l } } }
    private var allMeets: [Meeting] { let w = them ?? store.who; return store.meetings.filter { store.goes(w, $0) } }
    private var meets: [Meeting] { day == "mtg" ? allMeets : isDay ? store.meetings(of: them ?? store.who, on: day) : [] }
    /// 오전 a, 오후 p, 비면 하루 전체
    @State var half = ""
    private var full: [Stop] {
        if let l = myList { return l.ids.map { Stop(n: store.ex($0).name, dur: 15) } }
        return day == "pool" ? rt.pool : rt.days[day] ?? []
    }
    private var mid: Int { isDay ? store.cut(day, rt) : 0 }
    private var off: Int { isDay && half == "p" ? mid : 0 }
    private var stops: [Stop] { !isDay || half.isEmpty ? full : half == "a" ? Array(full.prefix(mid)) : Array(full.dropFirst(mid)) }
    /// 누른 그 부스. 부스가 여러 개인 회사도 누른 자리에 표시
    private var selLoc: Loc? { sel.flatMap { spot ?? store.loc(store.ex($0)) } }
    private var next: Stop? { stops.first { !isSeen($0.id) } }

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .bottom) {
                map.onAppear { cam.size = g.size; if cam.scale == 0 { start() } else { reframe(false) }; openFocus(); arrive() }
                    .onChange(of: g.size) { _, s in cam.size = s; reframe(false) }
                sheet(g.size.height)
                if let sel, panel < 0.6 { card(store.ex(sel)).padding(.horizontal, 12).padding(.bottom, g.size.height * panel + 10) }
                floors(g.size.height)
                topBar
            }
        }
        .ignoresSafeArea(.keyboard)
        .onChange(of: store.focus) { openFocus() }
        .onChange(of: store.who) { them = nil; sel = nil; if !isDay { turn(boothDay()) } }
        .onChange(of: store.lists) { if listID != nil && myList == nil { turn(boothDay()) } }
        .onChange(of: store.openList) { _, l in if let l { store.openList = nil; turn("L:" + l) } }
        .onChange(of: store.today) { if day != boothDay() { day = boothDay(); selecting = false; picked = []; sel = nil; showDay() } }
        .onChange(of: store.ready) { start(); openFocus(); arrive() }
        .navigationTitle(them.map { store.nm($0) + " 동선" } ?? "지도").navigationBarTitleDisplayMode(.inline)
        .toolbar(go == nil ? .hidden : .visible, for: .navigationBar)
        .navigationDestination(item: $detail) { CompanyDetail(e: $0, mapLink: false) }
        .sheet(isPresented: $picking) { PickView() }
        .sheet(item: $noting) { NoteSheet(e: $0) }
    }
    private var topBar: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                if go == nil { searchBar }
                venueBar
            }.padding(.horizontal, 12).padding(.top, 6).padding(.bottom, 8).background(.regularMaterial)
            if !query.isEmpty {
                ScrollView { LazyVStack(alignment: .leading, spacing: 0) { results }.padding(.bottom, 340) }.scrollDismissesKeyboard(.immediately).background(Color(.systemBackground))
            } else {
                buildBar
            }
        }.frame(maxHeight: .infinity, alignment: .top)
    }

    // MARK: 전시장, 층 고르기
    private var venueBar: some View {
        let hotels = Array(venues.dropFirst(3)), on = hotels.contains { $0.id == venue.id }
        return HStack(spacing: 4) {
            ForEach(venues.prefix(3), id: \.id) { v in Button { pick(v) } label: { seg(v.name, venue.id == v.id) }.buttonStyle(.plain) }
            Menu {
                ForEach(hotels, id: \.id) { v in Button { pick(v) } label: { Text(v.name + (count(v.halls) > 0 ? "  \(count(v.halls))곳" : "")) } }
            } label: { seg((on ? venue.name : "다른 호텔") + " ▾", on) }.accessibilityIdentifier("hotels")
        }.padding(3).background(Color(.tertiarySystemFill), in: Capsule())
    }
    /// 건물 고르기. 건물이 하나뿐이면 이름만
    @ViewBuilder private var buildBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            if venue.builds.count > 1 {
                HStack(spacing: 6) {
                    ForEach(venue.builds, id: \.0) { b in
                        let on = b.1.contains(hall), n = count(b.1)
                        Button { sel = nil; openHall(b.1.first { count([$0]) > 0 } ?? b.1[0]) } label: {
                            HStack(spacing: 4) {
                                Text(b.0).font(.footnote.weight(.semibold)).lineLimit(1).fixedSize()
                                if n > 0 { badge(n, on) }
                                if b.1.contains(where: hasMeet) { Circle().fill(.pink).frame(width: 6, height: 6) }
                            }.padding(.horizontal, 10).padding(.vertical, 7).foregroundStyle(on ? Color.white : Color.primary)
                                .background(on ? AnyShapeStyle(Color.blue) : AnyShapeStyle(.regularMaterial), in: Capsule()).contentShape(Capsule())
                        }.buttonStyle(.plain).accessibilityIdentifier("bld." + b.0)
                    }
                }
            }
            let name = hallNames[hall] ?? ""
            if venue.builds.count == 1 || name.contains("회의실") || name.contains("스위트") || name.contains("Level") {
                Text(name).font(.caption.weight(.semibold)).foregroundStyle(.secondary).padding(.horizontal, 10).padding(.vertical, 5).background(.regularMaterial, in: Capsule()).allowsHitTesting(false)
            }
        }.padding(.horizontal, 10).padding(.top, 9).frame(maxWidth: .infinity, alignment: .leading)
    }
    private func seg(_ t: String, _ on: Bool) -> some View {
        Text(t).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.75).foregroundStyle(Color.primary).frame(maxWidth: .infinity).padding(.vertical, 7)
            .background(on ? Color(.systemBackground) : Color.clear, in: Capsule()).contentShape(Capsule())
    }
    private func count(_ hs: [String]) -> Int { stops.filter { s in store.loc(store.ex(s.n)).map { hs.contains($0.hall) } ?? false }.count }
    private func hasMeet(_ h: String) -> Bool { meets.contains { !$0.n.isEmpty && store.loc(store.ex($0.n))?.hall == h } }
    private func pick(_ v: Venue) { sel = nil; openHall(v.halls.first { count([$0]) > 0 } ?? v.halls[0]) }
    @ViewBuilder private func floors(_ H: CGFloat) -> some View {
        if build.count > 1 && panel < 0.6 && query.isEmpty {
            let room = max(90, H * (1 - panel) - 164 - bar - cardRoom)
            VStack {
                ScrollViewReader { r in
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 2) { ForEach(build, id: \.self) { floorButton($0).id($0) } }.padding(3)
                    }
                    .onChange(of: hall) { _, h in withAnimation { r.scrollTo(h, anchor: .center) } }
                }
                .frame(width: 50, height: min(room, CGFloat(build.count) * 44 + 4))
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 13)).shadow(color: .black.opacity(0.14), radius: 5, y: 1)
                Spacer(minLength: 0)
            }.padding(.top, 156 + bar).padding(.trailing, 8).frame(maxWidth: .infinity, alignment: .trailing)
        }
    }
    private func floorButton(_ h: String) -> some View {
        let on = h == hall, n = count([h])
        return Button { sel = nil; openHall(h) } label: {
            VStack(spacing: 1) {
                Text(floorTabs[h] ?? "").font(.system(size: 14, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
                if n > 0 { badge(n, on) }
            }
            .frame(width: 44, height: 42).foregroundStyle(on ? Color.white : Color.primary).background(on ? Color.blue : Color.clear, in: RoundedRectangle(cornerRadius: 10)).contentShape(Rectangle())
            .overlay(alignment: .topTrailing) { if hasMeet(h) { Circle().fill(.pink).frame(width: 7, height: 7).padding(2) } }
        }.buttonStyle(.plain).accessibilityIdentifier("hall." + h).accessibilityLabel((hallNames[h] ?? h) + (n > 0 ? " \(n)곳" : ""))
    }
    private func badge(_ n: Int, _ on: Bool) -> some View {
        Text("\(n)").font(.system(size: 9, weight: .bold)).foregroundStyle(on ? dayColor(day) : Color.white).padding(.horizontal, 3.5).frame(minWidth: 14, minHeight: 14)
            .background(on ? Color.white : dayColor(day), in: Capsule())
    }
    private func openHall(_ h: String) {
        hall = h; insets(h)
        cam.world = store.data.halls[h]?.rect ?? .null
        goHome(false)
    }
    /// 화면을 꽉 채우고, 이 홀에 갈 곳이 있으면 거기부터 보이게
    private func goHome(_ animated: Bool) {
        let at = stops.lazy.filter { !isSeen($0.id) }.compactMap { store.loc(store.ex($0.n)) }.first { $0.hall == hall }?.c
        cam.home(at: at ?? (day == "mtg" ? meetLocs.first { $0.hall == hall }?.c : nil), animated: animated)
    }
    private func insets(_ h: String) {
        let many = (venues.flatMap(\.builds).first { $0.1.contains(h) }?.1.count ?? 1) > 1
        cam.inset = UIEdgeInsets(top: 150 + bar, left: 12, bottom: cam.size.height * min(panel, 0.6) + cardRoom, right: many ? 62 : 12)
    }
    private func reframe(_ animated: Bool) {
        insets(hall)
        if sel != nil, let l = selLoc, l.hall == hall { zoomTo(l, animated) } else { goHome(animated) }
    }
    private func zoomTo(_ l: Loc, _ animated: Bool) {
        let pad = max(18, min(l.rect.width, l.rect.height) * 0.4)
        cam.show(l.rect.insetBy(dx: -pad, dy: -min(pad, l.rect.height * 0.06)), max: 8, animated: animated)
    }

    // MARK: 지도
    private var map: some View {
        ZStack {
            Canvas { ctx, sz in draw(ctx, CGRect(origin: .zero, size: sz)) }.background(cLand).accessibilityHidden(true)
            MapGestures(cam: cam, edge: go != nil) { tap($0) }
        }.clipped()
    }
    private struct Pin { var p: CGPoint; var idx: [Int]; var ids: [String] }
    private struct Tag { let t: GraphicsContext.ResolvedText; let r: CGRect; let bg: Color }
    private func isBig(_ r: CGRect) -> Bool { r.width > 46 && r.height > 24 }
    private func dot(_ c: Color) -> GraphicsContext.Shading { GraphicsContext.Shading.color(c) }

    /// 자리를 먼저 다 정하고 그려서 글자끼리 안 겹치게
    private func draw(_ ctx: GraphicsContext, _ view: CGRect) {
        guard cam.scale > 0, let H = store.data.halls[hall] else { return }
        let tf = cam.tf
        let pins: [(Int, Stop, Loc)] = stops.enumerated().compactMap { i, s in store.loc(store.ex(s.n)).flatMap { l in l.hall == hall ? (i, s, l) : nil } }
        let gap: CGFloat = min(1.2, max(0.4, cam.scale * 0.9))
        drawFloor(ctx, H, tf, gap)
        // 자리 잡기
        var used: [CGRect] = [], marks: [(Pin, GraphicsContext.ResolvedText, CGRect)] = [], tags: [Tag] = []
        for g in clusters(pins, tf, view) {
            let t = ctx.resolve(Text(pinText(g)).font(.system(size: 11, weight: .bold)).foregroundStyle(.white))
            let w: CGFloat = max(20, t.measure(in: CGSize(width: 200, height: 20)).width + 10)
            let r = CGRect(x: g.p.x - w / 2, y: g.p.y - 10, width: w, height: 20)
            marks.append((g, t, r)); used.append(r.insetBy(dx: -2, dy: -2))
        }
        let mtg: [(Meeting, Loc)] = meets.compactMap { m in m.n.isEmpty ? nil : store.loc(store.ex(m.n)).flatMap { l in l.hall == hall ? (m, l) : nil } }
        for (m, l) in mtg { tag(ctx, (day == "mtg" ? dayLabel(m.d) + " " : "미팅 ") + m.s, .white, .pink, l.rect.applying(tf), view, true, &used, &tags) }
        if let sel, let l = selLoc, l.hall == hall, !isBig(l.rect.applying(tf)) {
            tag(ctx, store.ex(sel).name, Color.primary, Color(.systemBackground), l.rect.applying(tf), view, true, &used, &tags)
        }
        drawNames(ctx, H, tf, view, pins, gap, used)
        drawMarks(ctx, H, tf, view, &used)
        drawWay(ctx, H, tf)
        for (g, t, r) in marks {
            let done = g.ids.allSatisfy { isSeen($0) }, isNext = isDay && (next.map { g.ids.contains($0.id) } ?? false)
            let grow: CGFloat = isNext ? -4 : -2
            ctx.fill(Path(roundedRect: r.insetBy(dx: grow, dy: grow), cornerRadius: 14), with: dot(isNext ? dayColor(day).opacity(0.3) : .white))
            ctx.fill(Path(roundedRect: r, cornerRadius: 10), with: dot(done ? .gray : dayColor(day)))
            ctx.draw(t, at: CGPoint(x: r.midX, y: r.midY))
        }
        for (_, l) in mtg { ctx.stroke(Path(l.rect.applying(tf)), with: dot(.pink), lineWidth: 2.5) }
        if sel != nil, let l = selLoc, l.hall == hall { ctx.stroke(Path(roundedRect: l.rect.applying(tf), cornerRadius: 2), with: dot(.red), lineWidth: 3) }
        for g in tags {
            ctx.fill(Path(roundedRect: g.r.insetBy(dx: -1.5, dy: -1.5), cornerRadius: 6), with: dot(.white))
            ctx.fill(Path(roundedRect: g.r, cornerRadius: 5), with: dot(g.bg))
            ctx.draw(g.t, in: g.r.insetBy(dx: 6, dy: 3))
        }
    }
    private func drawFloor(_ ctx: GraphicsContext, _ H: Hall, _ tf: CGAffineTransform, _ gap: CGFloat) {
        let base = H.floor.applying(tf), e = H.empty.applying(tf), t = H.taken.applying(tf)
        var soft = ctx
        soft.addFilter(.shadow(color: .black.opacity(0.13), radius: 7, y: 2))
        soft.fill(base, with: dot(cFloor))
        ctx.fill(e, with: dot(cEmpty)); ctx.stroke(e, with: dot(cEmptyLine), lineWidth: 0.5)
        ctx.fill(t, with: dot(cBooth)); ctx.stroke(t, with: dot(cFloor), lineWidth: gap)
        ctx.stroke(base, with: dot(cWall), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
    }
    /// 통로를 따라 도는 길. 다음에 갈 구간은 진하게, 다녀온 구간은 안 그림
    private func drawWay(_ ctx: GraphicsContext, _ H: Hall, _ tf: CGAffineTransform) {
        let all = stops, up = next?.id
        guard isDay, all.count > 1 else { return }
        for i in 1..<all.count where !isSeen(all[i].id) {
            guard let a = store.loc(store.ex(all[i - 1].n)), let b = store.loc(store.ex(all[i].n)), a.hall == hall, b.hall == hall else { continue }
            var pts = store.walk.line(H, a.index, b.index).map { $0.applying(tf) }
            // 이름이 보이는 큰 부스는 글자를 안 가리게 부스 앞까지만
            if pts.count > 3 && isBig(a.rect.applying(tf)) { pts.removeFirst() }
            if pts.count > 3 && isBig(b.rect.applying(tf)) { pts.removeLast() }
            guard pts.count > 1 else { continue }
            var p = Path()
            p.addLines(pts)
            let now = all[i].id == up || (i == 1 && all[0].id == up), c = dayColor(day)
            ctx.stroke(p, with: dot(.white.opacity(0.9)), style: StrokeStyle(lineWidth: now ? 7 : 5, lineCap: .round, lineJoin: .round))
            ctx.stroke(p, with: dot(c.opacity(now ? 1 : 0.5)), style: StrokeStyle(lineWidth: now ? 4 : 2.5, lineCap: .round, lineJoin: .round))
            arrow(ctx, pts, c.opacity(now ? 1 : 0.7))
        }
    }
    /// 가장 긴 직선 가운데에 방향 표시
    private func arrow(_ ctx: GraphicsContext, _ pts: [CGPoint], _ c: Color) {
        var k = 0, most: CGFloat = 0
        for i in 1..<pts.count { let d = hypot(pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y); if d > most { most = d; k = i } }
        guard most > 34 else { return }
        let a = pts[k - 1], b = pts[k]
        let ux: CGFloat = (b.x - a.x) / most, uy: CGFloat = (b.y - a.y) / most
        let mx: CGFloat = (a.x + b.x) / 2, my: CGFloat = (a.y + b.y) / 2
        let bx: CGFloat = mx - ux * 4, by: CGFloat = my - uy * 4
        var p = Path()
        p.move(to: CGPoint(x: mx + ux * 7, y: my + uy * 7))
        p.addLine(to: CGPoint(x: bx - uy * 6, y: by + ux * 6))
        p.addLine(to: CGPoint(x: bx + uy * 6, y: by - ux * 6))
        p.closeSubpath()
        ctx.fill(p, with: dot(c)); ctx.stroke(p, with: dot(.white), lineWidth: 1)
    }
    /// 내가 담은 부스 색칠 + 이름은 온전히 들어갈 때만
    private func drawNames(_ ctx: GraphicsContext, _ H: Hall, _ tf: CGAffineTransform, _ view: CGRect, _ pins: [(Int, Stop, Loc)], _ gap: CGFloat, _ blocked: [CGRect]) {
        var mine: [Int: (Int, Stop)] = [:]
        for (i, s, l) in pins where mine[l.index] == nil { mine[l.index] = (i, s) }
        for (i, my) in mine where H.booths.indices.contains(i) {
            let p = H.booths[i].path.applying(tf)
            ctx.fill(p, with: dot(isSeen(my.1.id) ? .gray : dayColor(day))); ctx.stroke(p, with: dot(cFloor), lineWidth: gap)
        }
        for (i, b) in H.booths.enumerated() {
            let r = b.rect.applying(tf)
            guard r.width > 24, r.height > 11, r.intersects(view) else { continue }
            if let my = mine[i] {
                guard isBig(r) else { continue }
                let no = isSeen(my.1.id) ? "✓" : !isDay ? "" : "\(my.0 + 1 + off)"
                let full = no.isEmpty ? my.1.n : no + ". " + my.1.n
                if !label(ctx, full, r, .white, .bold, 13) { _ = label(ctx, no.isEmpty ? "●" : no, r, .white, .bold, 15) }
            } else if free(r, blocked) {
                if b.ex >= 0 && b.ex < store.data.exNames.count { _ = label(ctx, store.data.exNames[b.ex], r, .primary, .medium, 13) }
                else if r.width > 54 { _ = label(ctx, b.label.first?.isNumber == true ? "빈 부스" : b.label.replacingOccurrences(of: "_", with: " "), r, Color(.tertiaryLabel), .regular, 11) }
            }
        }
    }
    /// 입구, 화장실 같은 표시
    private func drawMarks(_ ctx: GraphicsContext, _ H: Hall, _ tf: CGAffineTransform, _ view: CGRect, _ used: inout [CGRect]) {
        for (n, c) in H.doors {
            let p = c.applying(tf)
            guard view.contains(p) else { continue }
            let t = ctx.resolve(Text(n + " 입구").font(.system(size: 9.5, weight: .bold)).foregroundStyle(Color.secondary)), m = t.measure(in: CGSize(width: 100, height: 20))
            let r = CGRect(x: p.x - m.width / 2 - 5, y: p.y - m.height / 2 - 2, width: m.width + 10, height: m.height + 4)
            guard free(r, used) else { continue }
            used.append(r)
            ctx.fill(Path(roundedRect: r, cornerRadius: 7), with: dot(cLand)); ctx.draw(t, at: CGPoint(x: r.midX, y: r.midY))
        }
        guard cam.zoomed > 1.5 else { return }
        for (k, c) in H.icons {
            let p = c.applying(tf), r = CGRect(x: p.x - 9, y: p.y - 9, width: 18, height: 18)
            guard view.intersects(r), free(r, used), let s = markIcons[k] else { continue }
            used.append(r)
            ctx.fill(Path(ellipseIn: r), with: dot(s.1))
            ctx.draw(ctx.resolve(Text(Image(systemName: s.0)).font(.system(size: 9.5, weight: .bold)).foregroundStyle(.white)), at: p)
        }
    }
    private func free(_ r: CGRect, _ used: [CGRect]) -> Bool { !used.contains { $0.intersects(r) } }
    /// 이름표 자리: 위, 아래, 오른쪽, 왼쪽 순으로 빈 곳
    private func tag(_ ctx: GraphicsContext, _ s: String, _ fg: Color, _ bg: Color, _ box: CGRect, _ view: CGRect, _ must: Bool, _ used: inout [CGRect], _ tags: inout [Tag]) {
        guard box.intersects(view) else { return }
        let t = ctx.resolve(Text(s).font(.system(size: 11, weight: .bold)).foregroundStyle(fg)), m = t.measure(in: CGSize(width: 190, height: 18))
        let w = m.width + 12, h = m.height + 6, dy = max(box.height / 2, 11) + 5, dx = max(box.width / 2, 12) + 5
        func at(_ x: CGFloat, _ y: CGFloat) -> CGRect { CGRect(x: min(max(x, 6), max(6, view.width - w - 6)), y: y, width: w, height: h) }
        let cx = box.midX, cy = box.midY
        let spots = [at(cx - w / 2, cy - dy - h), at(cx - w / 2, cy + dy), at(cx + dx, cy - h / 2), at(cx - dx - w, cy - h / 2), at(cx - w / 2, cy - dy - 2 * h - 6), at(cx - w / 2, cy + dy + h + 6)]
        guard let r = spots.first(where: { free($0, used) }) ?? (must ? spots[0] : nil) else { return }
        used.append(r); tags.append(Tag(t: t, r: r, bg: bg))
    }
    /// 붙어 있는 번호는 하나로 묶음 (2–5)
    private func clusters(_ pins: [(Int, Stop, Loc)], _ tf: CGAffineTransform, _ view: CGRect) -> [Pin] {
        var out: [Pin] = []
        for (i, s, l) in pins {
            if isBig(l.rect.applying(tf)) { continue }
            let p = l.c.applying(tf)
            guard view.insetBy(dx: -20, dy: -20).contains(p) else { continue }
            if let k = out.firstIndex(where: { abs($0.p.x - p.x) < 34 && abs($0.p.y - p.y) < 24 }) { out[k].idx.append(i); out[k].ids.append(s.id) }
            else { out.append(Pin(p: p, idx: [i], ids: [s.id])) }
        }
        return out
    }
    private func pinText(_ g: Pin) -> String {
        if !isDay { return g.idx.count > 1 ? "\(g.idx.count)곳" : isSeen(g.ids[0]) ? "✓" : "●" }
        if g.idx.count == 1 { return isSeen(g.ids[0]) ? "✓" : "\(g.idx[0] + 1 + off)" }
        let a = g.idx.map { $0 + off }.sorted()
        return a.last! - a.first! == a.count - 1 ? "\(a.first! + 1)–\(a.last! + 1)" : "\(a.first! + 1) 외 \(a.count - 1)"
    }
    /// 이름이 온전히 들어가면 그리고, 안 들어가면 안 그림 (확대하면 나옴)
    private func label(_ ctx: GraphicsContext, _ s: String, _ r: CGRect, _ color: Color, _ weight: Font.Weight, _ most: CGFloat) -> Bool {
        let box = r.insetBy(dx: 3, dy: 2)
        var longest: CGFloat = 1, total: CGFloat = 0
        for w in s.split(separator: " ") {
            var u: CGFloat = 0
            for c in w.unicodeScalars { u += c.value < 0x2E80 ? 0.6 : 1.02 }
            longest = max(longest, u); total += u + 0.3
        }
        var size: CGFloat = min(most, box.width / longest)
        while size >= 7 {
            if total * size * size <= box.width * box.height * 1.15 {
                let t = ctx.resolve(Text(s).font(.system(size: size, weight: weight)).foregroundStyle(color)), m = t.measure(in: CGSize(width: box.width, height: 500))
                let wide = s.split(separator: " ").map { ctx.resolve(Text(String($0)).font(.system(size: size, weight: weight))).measure(in: CGSize(width: 2000, height: 100)).width }.max() ?? 0
                if wide <= box.width && m.height <= box.height + 1 && m.width <= box.width + 1 {
                    ctx.draw(t, in: CGRect(x: box.midX - m.width / 2, y: box.midY - m.height / 2, width: m.width + 0.5, height: m.height))
                    return true
                }
            }
            size = size > 7 ? max(7, size - 1.5) : 0
        }
        return false
    }
    private func tap(_ p: CGPoint) {
        guard cam.scale > 0, let H = store.data.halls[hall] else { return }
        if typing { typing = false }
        let w = cam.point(p), s = cam.scale
        let hit = H.booths.firstIndex { $0.rect.contains(w) && $0.ex >= 0 && $0.ex < store.data.exNames.count }
        if let i = hit, min(H.booths[i].rect.width, H.booths[i].rect.height) * s >= 20 { choose(H, i); return }
        var near: [(Stop, CGFloat)] = []
        for x in stops { if let l = store.loc(store.ex(x.n)), l.hall == hall { let d = hypot(l.c.x - w.x, l.c.y - w.y) * s; if d < 26 { near.append((x, d)) } } }
        near.sort { $0.1 < $1.1 }
        if near.count > 1 && s < 3 { cam.zoom(2.8, p); aim = near[0].0.id; jump += 1; return }
        if let n = near.first { spot = nil; sel = n.0.id; follow(); insets(hall); if let l = selLoc { cam.reveal(l.rect) }; return }
        if let i = hit { choose(H, i); return }
        if let b = H.booths.first(where: { $0.rect.contains(w) && $0.ex < 0 }), b.rect.width * s > 24 {
            store.say(b.label.first?.isNumber == true ? "\(b.label) · 빈 부스 (업체 미정)" : "\(b.label) · 업체 부스 아님")
        }
        sel = nil
    }
    private func choose(_ H: Hall, _ i: Int) {
        spot = Loc(hall: H.id, index: i, rect: H.booths[i].rect)
        sel = norm(store.data.exNames[H.booths[i].ex])
        follow()
        insets(hall); cam.reveal(H.booths[i].rect)
    }
    /// 지도에서 누른 곳을 아래 목록에서도 보이게. 오전만 보던 중에 오후 부스를 누르면 전체로
    private func follow() {
        guard let id = sel, full.contains(where: { $0.id == id }) else { return }
        if !stops.contains(where: { $0.id == id }) { half = "" }
        // 몇 곳 없으면 위로 밀어 올리지 않고 처음부터 보이게
        aim = stops.count <= 3 ? "#top" : id; jump += 1
    }
    private func show(_ id: String) {
        query = ""; typing = false; spot = nil
        if panel > 0.6 { withAnimation(.snappy) { panel = 0.4 } }
        sel = id; follow()
        guard let l = store.loc(store.ex(id)) else { store.say("부스 번호 미정 · " + store.place(store.ex(id))); return }
        if l.hall != hall { openHall(l.hall) } else { insets(hall) }
        zoomTo(l, true)
    }
    private func arrive() {
        guard let go, !arrived, store.ready, cam.size.width > 0 else { return }
        arrived = true
        if let w = go.who, w != store.who { them = w }
        if let d = go.day, store.routeDays.contains(d) { day = d }
        if let id = go.id { if let d = store.dayOf(id) { day = d }; DispatchQueue.main.async { show(id) } }
        else if let f = go.from {
            landing = true; half = go.half ?? ""
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                if let l = store.loc(store.ex(f)) { openHall(l.hall) }
                aim = stops.count <= 3 ? "#top" : f; jump += 1; landing = false
            }
        } else { DispatchQueue.main.async { showDay() } }
    }
    private func openFocus() {
        guard go == nil, store.ready, let f = store.focus else { return }
        them = nil
        if let d = store.dayOf(f) ?? store.myMeetings.first(where: { !$0.n.isEmpty && norm($0.n) == f && boothDays.contains($0.d) })?.d, d != day { day = d; selecting = false; picked = [] }
        store.focus = nil
        DispatchQueue.main.async { show(f) }
    }
    /// 처음엔 다음에 갈 곳이 있는 홀부터
    private func start() {
        let l = UserDefaults.standard.string(forKey: "hall") == nil ? next.flatMap { store.loc(store.ex($0.n)) } : nil
        openHall(l?.hall ?? hall)
    }
    private var meetLocs: [Loc] { meets.compactMap { $0.n.isEmpty ? nil : store.loc(store.ex($0.n)) } }
    /// 아래 버튼으로 다른 묶음 보기
    private func turn(_ d: String) { day = d; half = ""; selecting = false; picked = []; sel = nil; showDay() }
    private func showDay() {
        let l = day == "mtg" ? meetLocs.first : next.flatMap { store.loc(store.ex($0.n)) }
        openHall(l?.hall ?? hall)
    }

    // MARK: 검색, 누른 기업
    private var searchBar: some View {
        HStack {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("기업, 부스 번호 검색", text: $query).focused($typing).autocorrectionDisabled().textInputAutocapitalization(.never).submitLabel(.search).accessibilityIdentifier("mapsearch")
            if !query.isEmpty || typing { Button { query = ""; typing = false } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }.accessibilityLabel("검색 닫기") }
        }.padding(.horizontal, 12).padding(.vertical, 8).background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
    }
    private func canStart(_ id: String) -> Bool { them == nil && isDay && full.count > 1 && store.dayOf(id) == day && !isSeen(id) && full.first { !isSeen($0.id) }?.id != id }
    private var cardRoom: CGFloat { sel == nil ? 14 : them == nil ? 150 : 106 }
    private func pill(_ t: String, _ icon: String, _ fg: Color, _ bg: Color) -> some View {
        HStack(spacing: 5) { Image(systemName: icon).font(.footnote.weight(.semibold)); Text(t).lineLimit(1).minimumScaleFactor(0.8) }
            .font(.subheadline.weight(.semibold)).foregroundStyle(fg).frame(maxWidth: .infinity).frame(height: 36).padding(.horizontal, 4).background(bg, in: Capsule()).contentShape(Capsule())
    }
    private func soft(_ c: Color) -> Color { c.opacity(0.12) }
    private func seenPill(_ id: String) -> some View {
        let s = isSeen(id)
        return Button { store.toggleSeen(id) } label: { pill("방문완료", s ? "checkmark.circle.fill" : "circle", s ? .green : .primary, s ? soft(.green) : Color(.tertiarySystemFill)) }
            .buttonStyle(.plain).accessibilityIdentifier("card.seen").accessibilityValue(s ? "체크됨" : "안 됨")
    }
    private func notePill(_ e: Exhibitor) -> some View {
        let has = store.notes[e.id] != nil
        return Button { noting = e } label: { pill("메모", has ? "note.text" : "square.and.pencil", has ? .blue : .primary, has ? soft(.blue) : Color(.tertiarySystemFill)) }
            .buttonStyle(.plain).accessibilityIdentifier("card.note").accessibilityValue(has ? "있음" : "없음")
    }
    /// 내 리스트를 보는 중이면 날짜 대신 그 리스트에 담기·빼기
    private func listPill(_ l: MyList, _ id: String) -> some View {
        let has = l.ids.contains(id)
        return Button { store.flipList(l.id, id); follow() } label: { pill(has ? "빼기" : "담기", has ? "minus" : "plus", has ? .red : .white, has ? soft(.red) : .blue) }
            .buttonStyle(.plain).accessibilityIdentifier("card.flip")
    }
    /// 날짜, 오전·오후, 빼기
    @ViewBuilder private func dayItems(_ id: String) -> some View {
        let d = store.dayOf(id), h = store.halfOf(id)
        Section("날짜") {
            ForEach(boothDays + ["pool"], id: \.self) { k in
                Button { if d != k { store.assign([id], to: k); follow() } } label: { if d == k { Label(dayName(k), systemImage: "checkmark") } else { Text(dayName(k)) } }
            }
        }
        if let d, let h, !store.isSeen(id) {
            Section("시간대") {
                ForEach(["a", "p"], id: \.self) { k in
                    Button { if h != k { store.setHalf(d, [id], k); if day == d { half = ""; follow() } } } label: { if h == k { Label(k == "a" ? "오전" : "오후", systemImage: "checkmark") } else { Text(k == "a" ? "오전" : "오후") } }
                }
            }
        }
        if d != nil { Button("동선에서 빼기", role: .destructive) { store.assign([id], to: nil) } }
    }
    private func dayPill(_ id: String) -> some View {
        let d = store.dayOf(id), h = store.halfOf(id)
        let t = d.map { dayLabel($0) + (h == "a" ? " 오전" : h == "p" ? " 오후" : "") } ?? "담기"
        return Menu { dayItems(id) } label: { pill(t, d == nil ? "plus" : "calendar", .white, d.map(dayColor) ?? .blue) }
            .menuOrder(.fixed).accessibilityIdentifier("card.day").accessibilityLabel(t)
    }
    /// 직접 순서 바꾸기
    @ViewBuilder private func orderMenu(_ id: String) -> some View {
        if them == nil, isDay, full.count > 1, let i = full.firstIndex(where: { $0.id == id }) {
            let n = full.count
            Menu {
                if i > 1 { Button("맨 위로") { move(id, i, 0) } }
                if i > 0 { Button("위로") { move(id, i, i - 1) } }
                if i < n - 1 { Button("아래로") { move(id, i, i + 1) } }
                if i < n - 2 { Button("맨 아래로") { move(id, i, n - 1) } }
            } label: { Label("순서 바꾸기", systemImage: "arrow.up.arrow.down") }.menuOrder(.fixed)
        }
    }
    private func move(_ id: String, _ i: Int, _ j: Int) { store.moveStop(day, i, to: j); if sel == id { follow() } }
    private func moreMenu(_ e: Exhibitor) -> some View {
        Menu {
            Button { detail = e } label: { Label("기업 정보", systemImage: "info.circle") }
            if canStart(e.id) { Button { store.startFrom(day, e.id); half = ""; reframe(true); follow() } label: { Label("여기서부터 돌기", systemImage: "flag") } }
            orderMenu(e.id)
            if them == nil {
                if myList != nil { Menu { dayItems(e.id) } label: { Label("날짜 동선", systemImage: "calendar") } }
                Menu { ListItems(ids: [e.id]) } label: { Label("내 리스트에 담기", systemImage: "text.badge.plus") }
            }
        } label: { Image(systemName: "ellipsis.circle").font(.title3).frame(width: 32, height: 32).contentShape(Rectangle()) }
            .menuOrder(.fixed).accessibilityLabel("더 보기").accessibilityIdentifier("card.more")
    }
    private func card(_ e: Exhibitor) -> some View {
        let t = store.info(e), tagged = ["s", "i", "t"].contains { !(t[$0] ?? "").isEmpty } || !store.mates(e.id).isEmpty
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(e.name).font(.headline).lineLimit(1).accessibilityIdentifier("card.name")
                    Text(store.loc(e) == nil && spot == nil ? "지도 미표시" : store.place(e)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle()).onTapGesture { detail = e }
                moreMenu(e)
                Button { sel = nil } label: { Image(systemName: "xmark").foregroundStyle(.secondary).frame(width: 32, height: 32).contentShape(Rectangle()) }.accessibilityLabel("닫기").accessibilityIdentifier("card.close")
            }
            if tagged { ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 5) { PriorityTags(e: e); MateTags(id: e.id) } } }
            if them == nil {
                HStack(spacing: 8) {
                    seenPill(e.id)
                    notePill(e)
                    if let l = myList { listPill(l, e.id) } else { dayPill(e.id) }
                }
            }
        }
        .padding(12).background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 14)).shadow(color: .black.opacity(0.18), radius: 8, y: 2)
    }

    // MARK: 아래 리스트
    private func sheet(_ H: CGFloat) -> some View {
        VStack(spacing: 0) {
            Capsule().fill(Color(.systemGray3)).frame(width: 38, height: 5).padding(.vertical, 9).frame(maxWidth: .infinity).contentShape(Rectangle())
                .gesture(DragGesture(coordinateSpace: .global).onChanged { v in if panelStart == nil { panelStart = panel }; panel = min(max((panelStart ?? panel) - v.translation.height / H, 0.16), 0.86) }
                    .onEnded { v in let e = (panelStart ?? panel) - v.predictedEndTranslation.height / H; panelStart = nil; withAnimation(.snappy) { panel = [0.18, 0.4, 0.86].min { abs($0 - e) < abs($1 - e) }! }; reframe(true) })
            HStack(spacing: 8) {
                if selecting { SelectAll(picked: $picked, visible: stops.map(\.id)); Spacer(minLength: 0); Text(picked.isEmpty ? "항목 선택" : "\(picked.count)곳 선택").font(.headline); Spacer(minLength: 0) } else { chips }
                if !stops.isEmpty && them == nil { Button(selecting ? "완료" : "선택") { withAnimation { selecting.toggle() }; picked = [] }.fixedSize() }
            }.padding(.horizontal, 16).padding(.bottom, 8)
            if let l = myList, !selecting { listBar(l).padding(.horizontal, 16).padding(.bottom, 8) }
            if isDay && full.count > 1 && !selecting {
                Picker("시간대", selection: $half) { Text("전체 \(full.count)").tag(""); Text("오전 \(mid)").tag("a"); Text("오후 \(full.count - mid)").tag("p") }
                    .pickerStyle(.segmented).padding(.horizontal, 16).padding(.bottom, 8).accessibilityIdentifier("half")
                    .onChange(of: half) { if sel == nil && !landing { showDay() } }
            }
            if isDay && full.count > 1 && !selecting && them == nil { StartMenu(day: day) { half = ""; sel = nil; showDay() }.padding(.horizontal, 16).padding(.bottom, 8) }
            ScrollViewReader { r in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) { route }.padding(.bottom, 260).id("#top")
                }.scrollDismissesKeyboard(.immediately)
                    .onChange(of: stops.count) { o, n in if n < o && n <= 3 { aim = "#top"; jump += 1 } }
                    .onChange(of: jump) { if let a = aim { DispatchQueue.main.async { withAnimation(.snappy) { r.scrollTo(a, anchor: .top) } } } }
            }
            if selecting { BulkBar(picked: $picked, selecting: $selecting, visible: stops.map(\.id), day: isDay ? day : nil, mine: listID) }
        }
        .frame(height: H * panel).frame(maxWidth: .infinity)
        .background(Color(.systemBackground), in: UnevenRoundedRectangle(topLeadingRadius: 18, topTrailingRadius: 18)).shadow(color: .black.opacity(0.12), radius: 10, y: -2)
    }
    private func chip(_ d: String, _ name: String, _ n: Int) -> some View {
        Button { turn(d) } label: {
            Text("\(name) \(n)").font(.subheadline.weight(.semibold)).lineLimit(1).fixedSize().padding(.horizontal, 11).padding(.vertical, 6)
                .foregroundStyle(day == d ? Color.white : Color.primary).background(day == d ? dayColor(d) : Color(.tertiarySystemFill), in: Capsule()).contentShape(Capsule())
        }.buttonStyle(.plain).id(d).accessibilityIdentifier("chip." + d)
    }
    /// 날짜, 미팅, 미정, 내 리스트. 옆으로 밀면 더 있음
    private var chips: some View {
        HStack(spacing: 8) {
            ScrollViewReader { r in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(store.routeDays, id: \.self) { d in chip(d, dayLabel(d), rt.days[d]?.count ?? 0) }
                        chip("mtg", "미팅", allMeets.count)
                        if them == nil { ForEach(store.lists) { l in chip("L:" + l.id, l.name, l.ids.count) } }
                        chip("pool", "미정", rt.pool.count)
                    }
                }
                .onChange(of: day) { _, d in withAnimation { r.scrollTo(d, anchor: .center) } }
            }
            if them == nil {
                Button { store.ask = ListAsk(open: true) } label: { Image(systemName: "plus").font(.subheadline.weight(.bold)).foregroundStyle(.blue).frame(width: 32, height: 32).background(Color(.tertiarySystemFill), in: Circle()).contentShape(Circle()) }
                    .buttonStyle(.plain).accessibilityLabel("새 리스트").accessibilityIdentifier("list.new")
            }
        }
    }
    /// 내 리스트 이름 줄. 이름 바꾸기, 날짜 동선에 담기, 삭제
    private func listBar(_ l: MyList) -> some View {
        HStack {
            Text(l.name).font(.headline).lineLimit(1)
            Spacer(minLength: 8)
            Menu {
                if !l.ids.isEmpty { Section("날짜 동선에도 담기") { ForEach(boothDays, id: \.self) { d in Button(dayName(d)) { store.sendList(l.id, to: d) } } } }
                Button { store.ask = ListAsk(edit: l.id) } label: { Label("이름 바꾸기", systemImage: "pencil") }
                Button(role: .destructive) { store.deleteList(l.id) } label: { Label("리스트 삭제", systemImage: "trash") }
            } label: { Image(systemName: "ellipsis.circle").font(.title3).frame(width: 36, height: 30).contentShape(Rectangle()) }
                .menuOrder(.fixed).accessibilityLabel("리스트 메뉴").accessibilityIdentifier("list.menu")
        }
    }
    private var emptyText: String {
        if let t = them { return store.nm(t) + " 동선이 비어 있습니다." }
        return myList != nil ? "지도에서 부스를 누르거나 검색해서 담으세요." : "담은 곳이 없습니다. 검색하거나 지도에서 부스를 선택하세요."
    }
    private func zoneHead(_ i: Int, _ z: String) -> String {
        let n = zoneNames[z] ?? "기타"
        return isDay ? (i + off < mid ? "오전 · " : "오후 · ") + n : n
    }
    @ViewBuilder private var route: some View {
        if !meets.isEmpty {
            if isDay { head("미팅 \(meets.count)", .pink) }
            ForEach(meets) { meetRow($0) }
            if isDay { head("방문 예정 \(stops.count)", dayColor(day)) }
        }
        if day == "mtg" {
            if meets.isEmpty { Text("예정된 미팅 없음").font(.subheadline).foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(24) }
        } else if stops.isEmpty {
            VStack(spacing: 12) { Text(emptyText).font(.subheadline).foregroundStyle(.secondary); if them == nil && myList == nil && store.route.count == 0 { Button("리스트에서 담기") { picking = true }.buttonStyle(.borderedProminent) } }.frame(maxWidth: .infinity).padding(24)
        }
        let order = stops.map { store.ex($0.n).zone }
        ForEach(Array(stops.enumerated()), id: \.element.id) { i, s in
            if day != "pool" && (i == 0 || order[i] != order[i - 1] || (isDay && i + off == mid)) { Text(zoneHead(i, order[i])).font(.footnote.weight(.bold)).foregroundStyle(.secondary).padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 2) }
            row(store.ex(s.n), i)
        }
    }
    private func head(_ t: String, _ c: Color) -> some View {
        HStack(spacing: 7) { RoundedRectangle(cornerRadius: 2).fill(c).frame(width: 4, height: 15); Text(t).font(.headline) }.padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 4)
    }
    private func meetRow(_ m: Meeting) -> some View {
        let on = !m.n.isEmpty && store.loc(store.ex(m.n)) != nil
        return HStack(spacing: 12) {
            Text(day == "mtg" ? dayLabel(m.d) + " " + m.s : m.s).font(.subheadline.weight(.bold)).monospacedDigit().foregroundStyle(.white).padding(.horizontal, 8).padding(.vertical, 5).background(.pink, in: RoundedRectangle(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 2) { Text(m.title).fontWeight(.medium).lineLimit(1); if !m.place.isEmpty { Text(m.place).font(.caption).foregroundStyle(.secondary).lineLimit(1) } }
            Spacer(minLength: 0)
            if on { Image(systemName: "mappin.circle").foregroundStyle(.pink) }
        }
        .padding(.horizontal, 16).padding(.vertical, 9).background(Color.pink.opacity(0.07)).contentShape(Rectangle())
        .onTapGesture { if on { show(store.ex(m.n).id) } else { store.say("부스 정보가 없는 미팅입니다") } }
    }
    @ViewBuilder private var results: some View {
        let q = norm(query)
        let hits = q.isEmpty ? [] : Array(store.data.ex.filter { $0.key.contains(q) }.map { e in (e, (e.id.hasPrefix(q) ? 0 : e.id.contains(q) ? 10 : 20) + store.rank(e)) }.sorted { $0.1 < $1.1 }.prefix(40).map(\.0))
        if hits.isEmpty { Text("검색 결과 없음").foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(24) }
        ForEach(hits) { e in row(e, nil).accessibilityElement(children: .contain).accessibilityIdentifier("hit." + e.id); Divider().padding(.leading, 16) }
    }
    private func row(_ e: Exhibitor, _ i: Int?) -> some View {
        let on = isSeen(e.id), here = listID.map { store.inList($0, e.id) } ?? (store.dayOf(e.id) == day)
        return HStack(spacing: 12) {
            if selecting && i != nil { Check(on: picked.contains(e.id)) }
            else if let i { Text(on ? "✓" : !isDay ? "·" : "\(i + 1 + off)").font(.caption.weight(.bold)).foregroundStyle(.white).frame(width: 24, height: 24).background(on ? .gray : dayColor(day), in: Circle()) }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) { if isDay && i != nil && e.id == next?.id { Text((i ?? 0) + off == 0 ? "출발" : "다음").font(.caption2.weight(.bold)).foregroundStyle(dayColor(day)) }; Text(e.name).lineLimit(1).foregroundStyle(on ? .secondary : .primary); if them == nil { NoteMark(id: e.id) } }
                HStack(spacing: 5) { PriorityTags(e: e); if them == nil { MateTags(id: e.id) }; Text(store.place(e)).font(.caption).foregroundStyle(.secondary).lineLimit(1); if store.loc(e) == nil { Text("지도 미표시").font(.caption2.weight(.semibold)).foregroundStyle(.orange).fixedSize() } }
            }
            Spacer(minLength: 0)
            if i != nil { if them != nil { if on { Image(systemName: "checkmark").font(.subheadline.weight(.bold)).foregroundStyle(.green) } } else if !selecting { SeenButton(id: e.id).padding(.trailing, -7) } }
            else if them == nil && day != "mtg" { Button { if let l = listID { store.flipList(l, e.id) } else { store.assign([e.id], to: here ? nil : day) } } label: { Image(systemName: here ? "checkmark.circle.fill" : "plus.circle.fill").font(.title2).foregroundStyle(here ? .green : .blue) }.buttonStyle(.plain).accessibilityIdentifier("add." + e.id) }
        }
        .padding(.horizontal, 16).padding(.vertical, 9).background(sel == e.id ? Color.blue.opacity(0.09) : .clear).contentShape(Rectangle())
        .onTapGesture { if selecting && i != nil { if picked.remove(e.id) == nil { picked.insert(e.id) } } else if sel == e.id && i != nil { detail = e } else { show(e.id) } }
        .contextMenu { Button("기업 정보") { detail = e }; if them == nil { Button("메모") { noting = e } }; if i != nil && them == nil { orderMenu(e.id); Button(on ? "완료 취소" : "방문완료") { store.toggleSeen(e.id) }; if canStart(e.id) { Button("여기서부터 돌기") { store.startFrom(day, e.id); half = ""; showDay() } }; Button("여러 개 선택") { withAnimation { selecting = true }; picked = [e.id] }; if let l = listID { Button("이 리스트에서 빼기", role: .destructive) { store.dropFrom(l, [e.id]) } } else { Button("미정으로") { store.assign([e.id], to: "pool") }; Button("동선에서 빼기", role: .destructive) { store.assign([e.id], to: nil) } } } }
    }
}
