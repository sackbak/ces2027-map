import SwiftUI

struct Venue { let id, name: String; let halls: [(String, [String])] }
let venues: [Venue] = [
    Venue(id: "LV", name: "LVCC", halls: [("전체", ["NN", "EE", "RR", "L", "E", "A", "B", "D", "C"]), ("웨스트홀", ["NN"]), ("웨스트 회의실", ["EE", "RR"]), ("노스홀", ["A"]), ("노스 회의실", ["E"]), ("센트럴홀", ["B", "L"]), ("사우스 1·2", ["D"]), ("사우스 3", ["C"])]),
    Venue(id: "VE", name: "베네시안", halls: [("전체", ["X", "M", "H", "Y", "J", "K", "U"]), ("2층 A–D", ["X"]), ("1층 유레카파크", ["M"]), ("3·4층", ["H", "Y"]), ("스위트 층", ["J", "K"]), ("스위트 업체", ["U"])]),
    Venue(id: "FO", name: "퐁텐블로", halls: [("전체", ["AAA", "G", "F", "FF", "FFF", "O"]), ("Foundry 4층", ["AAA"]), ("6층", ["G"]), ("2·3층", ["F", "FF", "FFF"]), ("스위트", ["O"])]),
    Venue(id: "HT", name: "다른 호텔", halls: [("전체", ["PP", "QQ", "W", "P", "GG", "Z", "CC", "DD", "II", "UU", "SS", "AA", "BB", "JJ", "YY", "ZZ", "MM", "N", "TT"]), ("윈", ["PP", "QQ"]), ("앙코르", ["W"]), ("윈·앙코르 스위트", ["P"]), ("ARIA", ["GG", "Z", "CC", "DD", "II", "UU", "SS"]), ("ARIA 스위트", ["AA"]), ("Vdara", ["BB", "JJ"]), ("코스모폴리탄", ["YY", "ZZ"]), ("벨라지오", ["MM"]), ("웨스트게이트", ["N"]), ("리조트월드", ["TT"])])]
let hallNames: [String: String] = [
    "NN": "웨스트홀", "EE": "웨스트 2·3층", "RR": "다이아몬드랏", "L": "플라자", "E": "노스홀 2층", "A": "노스홀", "B": "센트럴홀", "D": "사우스홀 1·2", "C": "사우스홀 3",
    "X": "2층 A–D", "M": "1층 유레카파크", "H": "3층", "Y": "4층", "J": "스위트 29·30층", "K": "스위트 34·35층", "U": "스위트 업체 (방 번호 없음)",
    "AAA": "Foundry 4층", "G": "6층", "F": "2층", "FF": "2M층", "FFF": "3층", "O": "스위트 업체 (방 번호 없음)",
    "GG": "이스트 플라자", "Z": "이스트 1층", "CC": "이스트 2층", "DD": "이스트 3층", "II": "웨스트 3층", "UU": "웨스트 1층", "SS": "웨스트 2층", "AA": "ARIA 스위트 업체 (방 번호 없음)",
    "BB": "Vdara 스위트 업체", "JJ": "Vdara 회의실", "PP": "윈 아래층", "QQ": "윈 위층", "P": "윈·앙코르 스위트 업체 (방 번호 없음)", "YY": "코스모 회의실", "ZZ": "코스모 스위트 업체", "MM": "벨라지오 스위트 업체", "N": "웨스트게이트 스위트 업체", "TT": "리조트월드 스위트 업체", "W": "앙코르 회의실"]

struct MapScreen: View {
    @EnvironmentObject var store: Store
    @State var venue = UserDefaults.standard.integer(forKey: "venue")
    @State var hall = UserDefaults.standard.integer(forKey: "hall")
    @State var day = "d6"
    @State var scale: CGFloat = 0
    @State var offset = CGSize.zero
    @State var size = CGSize.zero
    @State var lastDrag = CGSize.zero
    @State var lastMag: CGFloat = 1
    @State var sel: String?
    @State var panel: CGFloat = 0.46
    @State var panelStart: CGFloat?
    @State var query = ""
    @State var spot: Loc?
    @FocusState var typing: Bool
    @State var selecting = false
    @State var picked = Set<String>()
    @State var detail: Exhibitor?

    /// 그리는 건 늘 전시장 전체, 위 버튼은 그 자리로 이동만
    private var halls: [String] { venues[venue].halls[0].1 }
    private var framed: [String] { venues[venue].halls[hall].1 }
    private var meets: [Meeting] { day == "pool" ? [] : store.meetings(on: day) }
    private var stops: [Stop] { day == "pool" ? store.route.pool : store.route.days[day] ?? [] }
    /// 누른 그 부스. 부스가 여러 개인 회사도 누른 자리에 표시
    private var selLoc: Loc? { sel.flatMap { spot ?? store.loc(store.ex($0)) } }
    private var next: Stop? { stops.first { !store.isSeen($0.id) } }

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .bottom) {
                map.onAppear { size = g.size; if scale == 0 { fit() }; openFocus() }
                    .onChange(of: g.size) { _, s in size = s; if scale == 0 { fit() } }
                sheet(g.size.height)
                if let sel, panel < 0.6 { card(store.ex(sel)).padding(.horizontal, 12).padding(.bottom, g.size.height * panel + 10) }
                VStack(spacing: 0) { VStack(spacing: 8) {
                    searchBar
                    Picker("전시장", selection: $venue) { ForEach(venues.indices, id: \.self) { i in Text(venues[i].name).tag(i) } }.pickerStyle(.segmented)
                    if venues[venue].halls.count > 1 {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(venues[venue].halls.indices, id: \.self) { i in
                                    let h = venues[venue].halls[i], n = stops.filter { s in store.loc(store.ex(s.n)).map { h.1.contains($0.hall) } ?? false }.count
                                    Button(h.0 + (n > 0 && h.0 != "전체" ? " \(n)" : "")) { hall = i; sel = nil; withAnimation(.snappy) { fit() } }
                                        .font(.footnote.weight(.semibold)).padding(.horizontal, 11).padding(.vertical, 7).buttonStyle(.plain)
                                        .foregroundStyle(hall == i ? .white : .primary).background(hall == i ? AnyShapeStyle(Color.blue) : AnyShapeStyle(.regularMaterial), in: Capsule())
                                }
                            }
                        }
                    }
                }.padding(.horizontal, 12).padding(.top, 6).padding(.bottom, 8).background(.regularMaterial)
                    if !query.isEmpty {
                        ScrollView { LazyVStack(alignment: .leading, spacing: 0) { results }.padding(.bottom, 340) }.scrollDismissesKeyboard(.immediately).background(Color(.systemBackground))
                    }
                }.frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .ignoresSafeArea(.keyboard)
        .onChange(of: venue) { if hall >= venues[venue].halls.count || sel == nil { hall = 0 }; if sel == nil { withAnimation(.snappy) { fit() } } }
        .onChange(of: store.focus) { openFocus() }
        .onChange(of: store.ready) { fit(); openFocus() }
        .sheet(item: $detail) { CompanyDetail(e: $0) }
    }

    // MARK: 지도
    private var map: some View {
        let pins: [(Int, Stop, Loc)] = stops.enumerated().compactMap { i, s in store.loc(store.ex(s.n)).flatMap { l in halls.contains(l.hall) ? (i, s, l) : nil } }
        return Canvas { ctx, sz in
            guard scale > 0 else { return }
            let tf = CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: offset.width, ty: offset.height)
            draw(ctx, CGRect(origin: .zero, size: sz), tf, pins)
        }
        .background(Color(.systemGroupedBackground))
        .gesture(DragGesture(minimumDistance: 6).onChanged { v in
            offset.width += v.translation.width - lastDrag.width; offset.height += v.translation.height - lastDrag.height; lastDrag = v.translation
        }.onEnded { _ in lastDrag = .zero })
        .simultaneousGesture(MagnifyGesture().onChanged { v in zoom(v.magnification / lastMag, v.startLocation); lastMag = v.magnification }.onEnded { _ in lastMag = 1 })
        .simultaneousGesture(SpatialTapGesture().onEnded { tap($0.location) })
        .clipped()
    }
    private struct Pin { var p: CGPoint; var idx: [Int]; var ids: [String] }
    private struct Tag { let t: GraphicsContext.ResolvedText; let r: CGRect; let bg: Color }
    private func isBig(_ r: CGRect) -> Bool { r.width > 28 && r.height > 14 }

    /// 자리를 먼저 다 정하고 그려서 글자끼리 안 겹치게
    private func draw(_ ctx: GraphicsContext, _ view: CGRect, _ tf: CGAffineTransform, _ pins: [(Int, Stop, Loc)]) {
        var used: [CGRect] = [], marks: [(Pin, GraphicsContext.ResolvedText, CGRect)] = [], tags: [Tag] = [], titles: [(GraphicsContext.ResolvedText, CGRect)] = []
        for g in clusters(pins, tf, view) {
            let t = ctx.resolve(Text(pinText(g)).font(.system(size: 11, weight: .bold)).foregroundStyle(.white))
            let w = max(20, t.measure(in: CGSize(width: 200, height: 20)).width + 10), r = CGRect(x: g.p.x - w / 2, y: g.p.y - 10, width: w, height: 20)
            marks.append((g, t, r)); used.append(r.insetBy(dx: -2, dy: -2))
        }
        for (name, box) in titleBoxes() {
            let r = box.applying(tf)
            guard r.intersects(view) else { continue }
            let t = ctx.resolve(Text(name).font(.system(size: 11, weight: .bold)).foregroundStyle(Color.secondary)), m = t.measure(in: CGSize(width: 300, height: 20))
            guard m.height <= 130 * scale + 3 else { continue }
            let y = r.minY - 14 * scale - 1 - m.height
            let spots = [r.minX, r.midX - m.width / 2, r.maxX - m.width].map { CGRect(x: $0, y: y, width: m.width, height: m.height) }
            if let s = spots.first(where: { free($0, used) }) { titles.append((t, s)); used.append(s) }
        }
        for m in meets {
            guard !m.n.isEmpty, let l = store.loc(store.ex(m.n)), halls.contains(l.hall) else { continue }
            tag(ctx, "미팅 " + m.s, .white, .pink, l.rect.applying(tf), view, tf, true, &used, &tags)
        }
        if let sel, let l = selLoc, halls.contains(l.hall) {
            let r = l.rect.applying(tf)
            if !isBig(r) { tag(ctx, store.ex(sel).name, Color.primary, Color(.systemBackground), r, view, tf, true, &used, &tags) }
        } else if let n = next, let l = store.loc(store.ex(n.n)), halls.contains(l.hall) {
            let r = l.rect.applying(tf)
            if !isBig(r) { tag(ctx, n.n, Color.primary, Color(.systemBackground), r, view, tf, false, &used, &tags) }
        }
        let mine = Dictionary(pins.map { ("\($0.2.hall)/\($0.2.index)", ($0.0, $0.1)) }, uniquingKeysWith: { a, _ in a })
        for h in halls { if let H = store.data.halls[h] { drawHall(ctx, H, view, tf, mine, tags.map(\.r)) } }
        for (t, r) in titles { ctx.draw(t, in: r) }
        for (g, t, r) in marks {
            let done = g.ids.allSatisfy { store.isSeen($0) }, isNext = next.map { g.ids.contains($0.id) } ?? false
            ctx.fill(Path(roundedRect: r.insetBy(dx: isNext ? -3.5 : -2, dy: isNext ? -3.5 : -2), cornerRadius: 14), with: .color(isNext ? dayColor(day).opacity(0.35) : .white))
            ctx.fill(Path(roundedRect: r, cornerRadius: 10), with: .color(done ? .gray : dayColor(day)))
            ctx.draw(t, at: CGPoint(x: r.midX, y: r.midY))
        }
        for m in meets { if !m.n.isEmpty, let l = store.loc(store.ex(m.n)), halls.contains(l.hall) { ctx.stroke(Path(l.rect.applying(tf)), with: .color(.pink), lineWidth: 2.5) } }
        if sel != nil, let l = selLoc, halls.contains(l.hall) { ctx.stroke(Path(l.rect.applying(tf)), with: .color(.red), lineWidth: 3) }
        for g in tags {
            ctx.fill(Path(roundedRect: g.r.insetBy(dx: -1.5, dy: -1.5), cornerRadius: 6), with: .color(.white))
            ctx.fill(Path(roundedRect: g.r, cornerRadius: 5), with: .color(g.bg))
            ctx.draw(g.t, in: g.r.insetBy(dx: 6, dy: 3))
        }
    }
    private func free(_ r: CGRect, _ used: [CGRect]) -> Bool { !used.contains { $0.intersects(r) } }
    /// 이름표 자리: 위, 아래, 오른쪽, 왼쪽 순으로 빈 곳
    private func tag(_ ctx: GraphicsContext, _ s: String, _ fg: Color, _ bg: Color, _ box: CGRect, _ view: CGRect, _ tf: CGAffineTransform, _ must: Bool, _ used: inout [CGRect], _ tags: inout [Tag]) {
        guard box.intersects(view) else { return }
        let t = ctx.resolve(Text(s).font(.system(size: 11, weight: .bold)).foregroundStyle(fg)), m = t.measure(in: CGSize(width: 190, height: 18))
        let w = m.width + 12, h = m.height + 6, dy = max(box.height / 2, 11) + 5, dx = max(box.width / 2, 12) + 5
        func at(_ x: CGFloat, _ y: CGFloat) -> CGRect { CGRect(x: min(max(x, 6), max(6, view.width - w - 6)), y: y, width: w, height: h) }
        let cx = box.midX, cy = box.midY
        let spots = [at(cx - w / 2, cy - dy - h), at(cx - w / 2, cy + dy), at(cx + dx, cy - h / 2), at(cx - dx - w, cy - h / 2), at(cx - w / 2, cy - dy - 2 * h - 6), at(cx - w / 2, cy + dy + h + 6)]
        let others = halls.compactMap { store.data.halls[$0]?.rect.applying(tf) }.filter { !$0.contains(CGPoint(x: cx, y: cy)) }
        guard let r = spots.first(where: { free($0, used) && free($0, others) }) ?? (must ? spots.first { free($0, used) } ?? spots[0] : nil) else { return }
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
        if day == "pool" { return g.idx.count > 1 ? "\(g.idx.count)곳" : "·" }
        if g.idx.count == 1 { return store.isSeen(g.ids[0]) ? "✓" : "\(g.idx[0] + 1)" }
        let a = g.idx.sorted()
        return a.last! - a.first! == a.count - 1 ? "\(a.first! + 1)–\(a.last! + 1)" : "\(a.first! + 1) 외 \(a.count - 1)"
    }
    private func titleBoxes() -> [(String, CGRect)] {
        let v = venues[venue]
        if v.id == "HT" && scale < 0.16 {
            return v.halls.dropFirst().map { c in (c.0, c.1.compactMap { store.data.halls[$0]?.rect }.reduce(CGRect.null) { $0.union($1) }) }.filter { !$0.1.isNull }
        }
        return halls.compactMap { store.data.halls[$0] }.map { ($0.name, $0.rect) }
    }
    private func drawHall(_ ctx: GraphicsContext, _ H: Hall, _ view: CGRect, _ tf: CGAffineTransform, _ mine: [String: (Int, Stop)], _ blocked: [CGRect]) {
        let hr = H.rect.insetBy(dx: -14, dy: -14).applying(tf)
        guard hr.intersects(view) else { return }
        ctx.fill(Path(roundedRect: hr, cornerRadius: 6), with: .color(Color(.secondarySystemGroupedBackground)))
        var empty = Path(), taken = Path()
        var names: [(String, Bool, Bool, CGRect)] = []
        for (i, b) in H.booths.enumerated() {
            let r = b.rect.applying(tf)
            guard r.intersects(view) else { continue }
            let known = b.ex >= 0 && b.ex < store.data.exNames.count
            let my = mine["\(H.id)/\(i)"]
            if let my {
                let c = store.isSeen(my.1.id) ? Color.gray : dayColor(day), p = b.path.applying(tf)
                ctx.fill(p, with: .color(c)); ctx.stroke(p, with: .color(.white), lineWidth: 0.8)
            } else if known { taken.addPath(b.path, transform: tf) } else { empty.addPath(b.path, transform: tf) }
            guard isBig(r) else { continue }
            if let my {
                let no = store.isSeen(my.1.id) ? "✓ " : day == "pool" ? "" : "\(my.0 + 1). "
                names.append((no + my.1.n, true, true, r))
            } else { names.append((known ? store.data.exNames[b.ex] : b.label, known, false, r)) }
        }
        ctx.fill(empty, with: .color(Color(.systemGray6))); ctx.stroke(empty, with: .color(Color(.systemGray4)), lineWidth: 0.5)
        ctx.fill(taken, with: .color(Color(.systemGray5))); ctx.fill(taken, with: .color(.blue.opacity(0.07))); ctx.stroke(taken, with: .color(Color(.systemGray2)), lineWidth: 0.5)
        for (name, known, my, r) in names where free(r, blocked) { boothName(ctx, name, known, my, r) }
    }
    /// 단어 중간에서 안 끊기게 크기를 맞추고, 그래도 안 되면 한 줄로 줄임
    private func boothName(_ ctx: GraphicsContext, _ s: String, _ known: Bool, _ my: Bool, _ r: CGRect) {
        let box = r.insetBy(dx: 3, dy: 2)
        var longest: CGFloat = 1
        for w in s.split(separator: " ") {
            var u: CGFloat = 0
            for c in w.unicodeScalars { u += c.value < 0x2E80 ? 0.64 : 1.02 }
            longest = max(longest, u)
        }
        let want = min(known ? 12 : 8, box.width / longest), size = max(7, want)
        let color: Color = my ? .white : known ? .primary : .secondary
        let t = ctx.resolve(Text(s).font(.system(size: size, weight: my ? .bold : known ? .medium : .regular)).foregroundStyle(color))
        let line = size * 1.35
        let full = t.measure(in: CGSize(width: box.width, height: 400)).height
        let h = want < 7 ? line : min(full, max(line, (box.height / line).rounded(.down) * line))
        var c = ctx
        c.clip(to: Path(r))
        c.draw(t, in: CGRect(x: box.minX, y: box.midY - h / 2, width: box.width, height: h))
    }
    private func zoom(_ f: CGFloat, _ a: CGPoint) {
        let n = min(max(scale * f, 0.03), 8), k = n / scale
        offset = CGSize(width: a.x - (a.x - offset.width) * k, height: a.y - (a.y - offset.height) * k); scale = n
    }
    private func frame(_ r: CGRect, _ maxScale: CGFloat = 6) {
        guard size.width > 0, !r.isNull else { return }
        let top: CGFloat = 146, h = max(120, size.height * (1 - min(panel, 0.6)) - top - (sel == nil ? 16 : 108)), w = size.width - 28
        scale = min(w / max(r.width, 1), h / max(r.height, 1), maxScale)
        offset = CGSize(width: size.width / 2 - r.midX * scale, height: top + h / 2 - r.midY * scale)
    }
    private func fit() { frame(framed.compactMap { store.data.halls[$0]?.rect }.reduce(.null) { $0.union($1) }) }
    private func tap(_ p: CGPoint) {
        guard scale > 0 else { return }
        let w = CGPoint(x: (p.x - offset.width) / scale, y: (p.y - offset.height) / scale)
        for h in halls {
            guard let H = store.data.halls[h], H.rect.contains(w), let i = H.booths.firstIndex(where: { $0.rect.contains(w) && $0.ex >= 0 && $0.ex < store.data.exNames.count }) else { continue }
            let r = H.booths[i].rect
            if min(r.width, r.height) * scale >= 20 { choose(H, i); return }
        }
        let near = stops.compactMap { s in store.loc(store.ex(s.n)).flatMap { l in halls.contains(l.hall) ? (s, hypot(l.c.x - w.x, l.c.y - w.y) * scale) : nil } }.filter { $0.1 < 18 }.min { $0.1 < $1.1 }
        let around = stops.filter { s in store.loc(store.ex(s.n)).map { l in halls.contains(l.hall) && hypot(l.c.x - w.x, l.c.y - w.y) * scale < 26 && !isBig(CGRect(x: 0, y: 0, width: l.rect.width * scale, height: l.rect.height * scale)) } ?? false }
        if around.count > 1 && scale < 2 { withAnimation(.snappy) { zoom(2.6, p) }; return }
        if let near { spot = nil; sel = near.0.id; return }
        for h in halls {
            guard let H = store.data.halls[h], H.rect.contains(w) else { continue }
            if scale < 0.2, let i = venues[venue].halls.firstIndex(where: { $0.0 != "전체" && $0.1.contains(h) }), i != hall { hall = i; withAnimation(.snappy) { fit() }; return }
            if let i = H.booths.firstIndex(where: { $0.rect.contains(w) && $0.ex >= 0 && $0.ex < store.data.exNames.count }) { choose(H, i); return }
        }
        sel = nil
    }
    private func choose(_ H: Hall, _ i: Int) {
        spot = Loc(hall: H.id, index: i, rect: H.booths[i].rect)
        sel = norm(store.data.exNames[H.booths[i].ex])
    }
    private func show(_ id: String) {
        query = ""; typing = false; spot = nil
        if panel > 0.6 { panel = 0.46 }
        guard let l = store.loc(store.ex(id)), let v = venues.firstIndex(where: { $0.halls.contains { $0.1.contains(l.hall) } }) else { sel = id; store.say("부스 번호가 없어서 지도에 표시 못 해 · " + store.place(store.ex(id))); return }
        sel = id
        let i = venues[v].halls.firstIndex { $0.0 != "전체" && $0.1.contains(l.hall) } ?? 0
        withAnimation(.snappy) { venue = v; hall = i; let pad = max(18, min(l.rect.width, l.rect.height) * 0.4); frame(l.rect.insetBy(dx: -pad, dy: -min(pad, l.rect.height * 0.06)), 8) }
    }
    private func openFocus() {
        guard store.ready, let f = store.focus else { return }
        if let d = store.dayOf(f), d != day { day = d; selecting = false; picked = [] }
        store.focus = nil
        DispatchQueue.main.async { show(f) }
    }
    private func showDay() {
        if let l = stops.first(where: { !store.isSeen($0.id) }).flatMap({ store.loc(store.ex($0.n)) }), let v = venues.firstIndex(where: { $0.halls.contains { $0.1.contains(l.hall) } }) { venue = v; hall = 0 }
        withAnimation(.snappy) { fit() }
    }

    // MARK: 검색, 누른 기업
    private var searchBar: some View {
        HStack {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("기업, 부스 번호 검색", text: $query).focused($typing).autocorrectionDisabled().textInputAutocapitalization(.never).submitLabel(.search).accessibilityIdentifier("mapsearch")
            if !query.isEmpty || typing { Button { query = ""; typing = false } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }.accessibilityLabel("검색 닫기") }
        }.padding(.horizontal, 12).padding(.vertical, 8).background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
    }
    private func card(_ e: Exhibitor) -> some View {
        let on = store.dayOf(e.id)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 14) {
                Text(e.name).font(.headline).lineLimit(1).accessibilityIdentifier("card.name")
                Spacer(minLength: 0)
                Button { detail = e } label: { Image(systemName: "info.circle") }.accessibilityLabel("정보 보기")
                Button { sel = nil } label: { Image(systemName: "xmark").foregroundStyle(.secondary) }.accessibilityLabel("닫기")
            }
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 3) { HStack(spacing: 5) { PriorityTags(e: e) }; Text(store.loc(e) == nil && spot == nil ? "지도에 없음" : store.place(e)).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                Spacer(minLength: 4)
                ForEach(boothDays + ["pool"], id: \.self) { d in
                    Button { store.assign([e.id], to: on == d ? nil : d) } label: {
                        HStack(spacing: 3) { Image(systemName: on == d ? "checkmark" : "plus").font(.caption2.weight(.bold)); Text(dayLabel(d)) }
                            .font(.subheadline.weight(.semibold)).fixedSize().padding(.horizontal, 10).padding(.vertical, 7)
                            .foregroundStyle(on == d ? .white : dayColor(d)).background(on == d ? dayColor(d) : dayColor(d).opacity(0.12), in: Capsule())
                    }.buttonStyle(.plain).accessibilityIdentifier("card." + d).accessibilityValue(on == d ? "담김" : "")
                }
            }
        }
        .padding(12).background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 14)).shadow(color: .black.opacity(0.18), radius: 8, y: 2)
    }

    // MARK: 아래 리스트
    private func sheet(_ H: CGFloat) -> some View {
        VStack(spacing: 0) {
            Capsule().fill(Color(.systemGray3)).frame(width: 38, height: 5).padding(.vertical, 9).frame(maxWidth: .infinity).contentShape(Rectangle())
                .gesture(DragGesture(coordinateSpace: .global).onChanged { v in if panelStart == nil { panelStart = panel }; panel = min(max((panelStart ?? panel) - v.translation.height / H, 0.2), 0.86) }
                    .onEnded { v in let e = (panelStart ?? panel) - v.predictedEndTranslation.height / H; panelStart = nil; withAnimation(.snappy) { panel = [0.22, 0.46, 0.86].min { abs($0 - e) < abs($1 - e) }! } })
            HStack(spacing: 8) {
                ForEach(store.routeDays + ["pool"], id: \.self) { d in
                    let n = d == "pool" ? store.route.pool.count : store.route.days[d]?.count ?? 0
                    Button("\(dayLabel(d)) \(n)") { day = d; selecting = false; picked = []; sel = nil; showDay() }.font(.subheadline.weight(.semibold)).padding(.horizontal, 11).padding(.vertical, 6).buttonStyle(.plain)
                        .foregroundStyle(day == d ? .white : .primary).background(day == d ? dayColor(d) : Color(.tertiarySystemFill), in: Capsule())
                }
                Spacer(minLength: 0)
                if !stops.isEmpty { Button(selecting ? "완료" : "선택") { withAnimation { selecting.toggle() }; picked = [] }.fixedSize() }
            }.padding(.horizontal, 16).padding(.bottom, 8)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) { route }.padding(.bottom, 16)
            }.scrollDismissesKeyboard(.immediately)
            if selecting { BulkBar(picked: $picked, visible: stops.map(\.id)) }
        }
        .frame(height: H * panel).frame(maxWidth: .infinity)
        .background(Color(.systemBackground), in: UnevenRoundedRectangle(topLeadingRadius: 18, topTrailingRadius: 18)).shadow(color: .black.opacity(0.12), radius: 10, y: -2)
    }
    @ViewBuilder private var route: some View {
        if !meets.isEmpty {
            head("미팅 \(meets.count)", .pink)
            ForEach(meets) { meetRow($0) }
            head("볼 곳 \(stops.count)", dayColor(day))
        }
        if stops.isEmpty {
            VStack(spacing: 12) { Text("아직 비어 있어. 위에서 검색하거나 지도에서 부스를 눌러줘.").font(.subheadline).foregroundStyle(.secondary); if store.route.count == 0 { Menu("팀 리스트로 추천 동선 만들기") { Button("전략 리스트 기준") { store.recommend(["s"]); showDay() }; Button("투자 리스트 기준") { store.recommend(["i"]); showDay() }; Button("둘 다") { store.recommend(["s", "i"]); showDay() } }.buttonStyle(.borderedProminent) } }.frame(maxWidth: .infinity).padding(24)
        }
        let order = stops.map { store.ex($0.n).zone }
        ForEach(Array(stops.enumerated()), id: \.element.id) { i, s in
            if day != "pool" && (i == 0 || order[i] != order[i - 1]) { Text(zoneNames[order[i]] ?? "기타").font(.footnote.weight(.bold)).foregroundStyle(.secondary).padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 2) }
            row(store.ex(s.n), i)
        }
    }
    private func head(_ t: String, _ c: Color) -> some View {
        HStack(spacing: 7) { RoundedRectangle(cornerRadius: 2).fill(c).frame(width: 4, height: 15); Text(t).font(.headline) }.padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 4)
    }
    private func meetRow(_ m: Meeting) -> some View {
        let on = !m.n.isEmpty && store.loc(store.ex(m.n)) != nil
        return HStack(spacing: 12) {
            Text(m.s).font(.subheadline.weight(.bold)).monospacedDigit().foregroundStyle(.white).padding(.horizontal, 8).padding(.vertical, 5).background(.pink, in: RoundedRectangle(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 2) { Text(m.title).fontWeight(.medium).lineLimit(1); if !m.place.isEmpty { Text(m.place).font(.caption).foregroundStyle(.secondary).lineLimit(1) } }
            Spacer(minLength: 0)
            if on { Image(systemName: "mappin.circle").foregroundStyle(.pink) }
        }
        .padding(.horizontal, 16).padding(.vertical, 9).background(Color.pink.opacity(0.07)).contentShape(Rectangle())
        .onTapGesture { if on { show(store.ex(m.n).id) } else { store.say("부스가 연결 안 된 미팅이야") } }
    }
    @ViewBuilder private var results: some View {
        let q = norm(query)
        let hits = q.isEmpty ? [] : Array(store.data.ex.filter { $0.key.contains(q) }.map { e in (e, (e.id.hasPrefix(q) ? 0 : e.id.contains(q) ? 10 : 20) + store.rank(e)) }.sorted { $0.1 < $1.1 }.prefix(40).map(\.0))
        if hits.isEmpty { Text("검색 결과 없음").foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(24) }
        ForEach(hits) { e in row(e, nil).accessibilityElement(children: .contain).accessibilityIdentifier("hit." + e.id); Divider().padding(.leading, 16) }
    }
    private func row(_ e: Exhibitor, _ i: Int?) -> some View {
        let on = store.isSeen(e.id), here = store.dayOf(e.id) == day
        return HStack(spacing: 12) {
            if selecting && i != nil { Check(on: picked.contains(e.id)) }
            else if let i { Text(on ? "✓" : day == "pool" ? "·" : "\(i + 1)").font(.caption.weight(.bold)).foregroundStyle(.white).frame(width: 24, height: 24).background(on ? .gray : dayColor(day), in: Circle()) }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) { if e.id == next?.id && i != nil { Text(i == 0 ? "시작" : "다음").font(.caption2.weight(.bold)).foregroundStyle(dayColor(day)) }; Text(e.name).lineLimit(1).foregroundStyle(on ? .secondary : .primary) }
                HStack(spacing: 5) { PriorityTags(e: e); Text(store.place(e)).font(.caption).foregroundStyle(.secondary).lineLimit(1); if store.loc(e) == nil { Text("지도에 없음").font(.caption2.weight(.semibold)).foregroundStyle(.orange).fixedSize() } }
            }
            Spacer(minLength: 0)
            if i != nil { if !selecting { Button { store.toggleSeen(e.id) } label: { Check(on: on, color: .green) }.buttonStyle(.plain) } }
            else { Button { store.assign([e.id], to: here ? nil : day) } label: { Image(systemName: here ? "checkmark.circle.fill" : "plus.circle.fill").font(.title2).foregroundStyle(here ? .green : .blue) }.buttonStyle(.plain) }
        }
        .padding(.horizontal, 16).padding(.vertical, 9).background(sel == e.id ? Color.blue.opacity(0.09) : .clear).contentShape(Rectangle())
        .onTapGesture { if selecting && i != nil { if picked.remove(e.id) == nil { picked.insert(e.id) } } else if sel == e.id && i != nil { detail = e } else { show(e.id) } }
        .contextMenu { Button("정보 보기") { detail = e }; if i != nil { Button("미정으로") { store.assign([e.id], to: "pool") }; Button("동선에서 빼기", role: .destructive) { store.assign([e.id], to: nil) } } }
    }
}
