import SwiftUI

struct Venue { let id, name: String; let halls: [(String, [String])] }
let venues: [Venue] = [
    Venue(id: "LV", name: "LVCC", halls: [("전체", ["NN", "EE", "RR", "L", "E", "A", "B", "D", "C"]), ("웨스트홀", ["NN"]), ("웨스트 회의실", ["EE", "RR"]), ("노스홀", ["A"]), ("노스 회의실", ["E"]), ("센트럴홀", ["B", "L"]), ("사우스 1·2", ["D"]), ("사우스 3", ["C"])]),
    Venue(id: "VE", name: "베네시안", halls: [("전체", ["X", "M", "H", "Y", "J", "K", "U"]), ("2층 A–D", ["X"]), ("1층 유레카파크", ["M"]), ("3·4층", ["H", "Y"]), ("스위트", ["J", "K", "U"])]),
    Venue(id: "FO", name: "퐁텐블로", halls: [("전체", ["AAA", "G", "F", "FF", "FFF", "O"]), ("Foundry 4층", ["AAA"]), ("6층", ["G"]), ("2·3층", ["F", "FF", "FFF"]), ("스위트", ["O"])]),
    Venue(id: "HT", name: "다른 호텔", halls: [("전체", ["GG", "Z", "CC", "DD", "II", "UU", "SS", "AA", "BB", "JJ", "PP", "QQ", "P", "YY", "ZZ", "MM", "N", "TT", "W"]), ("ARIA", ["GG", "Z", "CC", "DD", "II", "UU", "SS", "AA"]), ("Vdara", ["BB", "JJ"]), ("윈·앙코르", ["PP", "QQ", "P"]), ("코스모폴리탄", ["YY", "ZZ"]), ("벨라지오", ["MM"]), ("웨스트게이트", ["N"]), ("리조트월드", ["TT"]), ("비치랏", ["W"])])]
let hallNames: [String: String] = [
    "NN": "웨스트홀", "EE": "웨스트 2·3층", "RR": "다이아몬드랏", "L": "플라자", "E": "노스홀 2층", "A": "노스홀", "B": "센트럴홀", "D": "사우스홀 1·2", "C": "사우스홀 3",
    "X": "2층 A–D", "M": "1층 유레카파크", "H": "3층", "Y": "4층", "J": "스위트 29·30층", "K": "스위트 34·35층", "U": "베네시안·팔라조 스위트",
    "AAA": "Foundry 4층", "G": "6층", "F": "2층", "FF": "2M층", "FFF": "3층", "O": "퐁텐블로 스위트",
    "GG": "이스트 플라자", "Z": "이스트 1층", "CC": "이스트 2층", "DD": "이스트 3층", "II": "웨스트 3층", "UU": "웨스트 1층", "SS": "웨스트 2층", "AA": "ARIA 스위트",
    "BB": "Vdara 스위트", "JJ": "Vdara 회의실", "PP": "윈 Lower", "QQ": "윈 Upper", "P": "윈·앙코르 스위트", "YY": "코스모 회의실", "ZZ": "코스모 스위트", "MM": "벨라지오 스위트", "N": "웨스트게이트 스위트", "TT": "리조트월드", "W": "비치랏"]

struct MapScreen: View {
    @EnvironmentObject var store: Store
    @State var venue = 0
    @State var hall = 0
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
    @State var selecting = false
    @State var picked = Set<String>()
    @State var detail: Exhibitor?

    /// 그리는 건 늘 전시장 전체, 위 버튼은 그 자리로 이동만
    private var halls: [String] { venues[venue].halls[0].1 }
    private var framed: [String] { venues[venue].halls[hall].1 }
    private var meets: [Meeting] { day == "pool" ? [] : store.meetings(on: day) }
    private var stops: [Stop] { day == "pool" ? store.route.pool : store.route.days[day] ?? [] }
    private var next: Stop? { stops.first { !store.isSeen($0.id) } }

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .bottom) {
                map.onAppear { size = g.size; if scale == 0 { fit() }; openFocus() }
                    .onChange(of: g.size) { _, s in size = s; if scale == 0 { fit() } }
                VStack(spacing: 8) {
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
                }.padding(.horizontal, 12).padding(.top, 6).padding(.bottom, 8).background(.regularMaterial).frame(maxHeight: .infinity, alignment: .top)
                sheet(g.size.height)
            }
        }
        .onChange(of: venue) { if hall >= venues[venue].halls.count || sel == nil { hall = 0 }; if sel == nil { withAnimation(.snappy) { fit() } } }
        .onChange(of: store.focus) { openFocus() }
        .onChange(of: store.ready) { fit(); openFocus() }
        .onChange(of: day) { selecting = false; picked = []; sel = nil; showDay() }
        .sheet(item: $detail) { CompanyDetail(e: $0) }
    }

    // MARK: 지도
    private var map: some View {
        let pins = stops.enumerated().compactMap { i, s in store.loc(store.ex(s.n)).flatMap { l in halls.contains(l.hall) ? (i, s, l) : nil } }
        let mine = Dictionary(pins.map { ("\($0.2.hall)/\($0.2.index)", $0.1) }, uniquingKeysWith: { a, _ in a })
        let selLoc = sel.flatMap { store.loc(store.ex($0)) }
        return Canvas { ctx, sz in
            guard scale > 0 else { return }
            let tf = CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: offset.width, ty: offset.height)
            let view = CGRect(origin: .zero, size: sz)
            for h in halls {
                guard let H = store.data.halls[h] else { continue }
                hallTitle(ctx, H, tf)
                let hr = H.rect.insetBy(dx: -14, dy: -14).applying(tf)
                guard hr.intersects(view) else { continue }
                ctx.fill(Path(roundedRect: hr, cornerRadius: 6), with: .color(Color(.secondarySystemGroupedBackground)))
                var plain = Path()
                var names: [(String, Bool, CGRect)] = []
                for (i, b) in H.booths.enumerated() {
                    let r = b.rect.applying(tf)
                    guard r.intersects(view) else { continue }
                    if let s = mine["\(h)/\(i)"] {
                        let c = store.isSeen(s.id) ? Color.gray : dayColor(day), p = b.path.applying(tf)
                        ctx.fill(p, with: .color(c.opacity(0.55))); ctx.stroke(p, with: .color(c), lineWidth: 1.2)
                    } else { plain.addPath(b.path, transform: tf) }
                    if r.width > 28, r.height > 14 {
                        // 공동관이어도 내가 담은 기업 이름이 먼저
                        let known = b.ex >= 0 && b.ex < store.data.exNames.count
                        if let s = mine["\(h)/\(i)"] { names.append((s.n, true, r)) }
                        else { names.append((known ? store.data.exNames[b.ex] : b.label, known, r)) }
                    }
                }
                ctx.fill(plain, with: .color(Color(.systemGray5))); ctx.stroke(plain, with: .color(Color(.systemGray3)), lineWidth: 0.5)
                // 이름은 부스를 다 칠한 뒤에 써야 가려지지 않음
                for (name, known, r) in names {
                    let size = min(12, max(7, r.width / 6))
                    let text = Text(name).font(.system(size: known ? size : 7, weight: known ? .medium : .regular)).foregroundStyle(known ? Color.primary : Color.secondary)
                    let box = r.insetBy(dx: 2, dy: 2)
                    var t = ctx
                    t.clip(to: Path(box))
                    let m = t.resolve(text)
                    let fit = m.measure(in: CGSize(width: box.width, height: 400))
                    let h = min(fit.height, max(box.height, size * 1.3))
                    t.draw(m, in: CGRect(x: box.minX, y: box.midY - h / 2, width: box.width, height: h))
                }
            }
            for (i, s, l) in pins.reversed() {
                let br = l.rect.applying(tf), zoomed = br.width > 28 && br.height > 14
                let p = zoomed ? CGPoint(x: br.minX, y: br.minY) : l.c.applying(tf), nx = s.id == next?.id, r: CGFloat = nx && !zoomed ? 14 : 10
                guard view.insetBy(dx: -20, dy: -20).contains(p) else { continue }
                let c = store.isSeen(s.id) ? Color.gray : dayColor(day), box = CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)
                ctx.fill(Path(ellipseIn: box.insetBy(dx: -2, dy: -2)), with: .color(.white)); ctx.fill(Path(ellipseIn: box), with: .color(c))
                ctx.draw(Text(store.isSeen(s.id) ? "✓" : day == "pool" ? "·" : "\(i + 1)").font(.system(size: nx ? 14 : 11, weight: .bold)).foregroundStyle(.white), at: p)
                if nx && sel == nil && !zoomed { label(&ctx, s.n, p, r) }
            }
            for m in meets { meetPin(ctx, m, tf) }
            if let l = selLoc, halls.contains(l.hall), let sel {
                ctx.stroke(Path(l.rect.applying(tf)), with: .color(.red), lineWidth: 3)
                label(&ctx, store.ex(sel).name, l.c.applying(tf), max(12, l.rect.height * scale / 2))
            }
        }
        .background(Color(.systemGroupedBackground))
        .gesture(DragGesture(minimumDistance: 6).onChanged { v in
            offset.width += v.translation.width - lastDrag.width; offset.height += v.translation.height - lastDrag.height; lastDrag = v.translation
        }.onEnded { _ in lastDrag = .zero })
        .simultaneousGesture(MagnifyGesture().onChanged { v in zoom(v.magnification / lastMag, v.startLocation); lastMag = v.magnification }.onEnded { _ in lastMag = 1 })
        .simultaneousGesture(SpatialTapGesture().onEnded { tap($0.location) })
        .clipped()
    }
    private func hallTitle(_ ctx: GraphicsContext, _ H: Hall, _ tf: CGAffineTransform) {
        let r = H.rect.applying(tf)
        let t = ctx.resolve(Text(H.name).font(.system(size: 11, weight: .bold)).foregroundStyle(Color.secondary))
        let m = t.measure(in: CGSize(width: 300, height: 20))
        guard H.id == "RR" || m.width <= r.width + 130 * scale * 0.8, m.height <= 130 * scale + 2 || scale > 0.075 else { return }
        ctx.draw(t, at: CGPoint(x: r.minX, y: r.minY - 14 * scale - 1), anchor: .bottomLeading)
    }
    /// 미팅은 번호 핀과 다르게 분홍 시간표로
    private func meetPin(_ ctx: GraphicsContext, _ m: Meeting, _ tf: CGAffineTransform) {
        guard !m.n.isEmpty, let l = store.loc(store.ex(m.n)), halls.contains(l.hall) else { return }
        let r = l.rect.applying(tf)
        ctx.stroke(Path(r), with: .color(.pink), lineWidth: 2.5)
        let t = ctx.resolve(Text("미팅 " + m.s).font(.system(size: 11, weight: .bold)).foregroundStyle(.white)), s = t.measure(in: CGSize(width: 120, height: 20))
        let b = CGRect(x: r.midX - s.width / 2 - 6, y: min(r.minY, r.midY - 12) - s.height - 8, width: s.width + 12, height: s.height + 6)
        ctx.fill(Path(roundedRect: b.insetBy(dx: -1.5, dy: -1.5), cornerRadius: 6), with: .color(.white))
        ctx.fill(Path(roundedRect: b, cornerRadius: 5), with: .color(.pink))
        ctx.draw(t, in: b.insetBy(dx: 6, dy: 3))
    }
    private func label(_ ctx: inout GraphicsContext, _ s: String, _ p: CGPoint, _ r: CGFloat) {
        let t = ctx.resolve(Text(s).font(.system(size: 12, weight: .bold)).foregroundStyle(Color.primary)), m = t.measure(in: CGSize(width: 200, height: 20))
        let b = CGRect(x: p.x - m.width / 2 - 6, y: p.y + r + 5, width: m.width + 12, height: m.height + 6)
        ctx.fill(Path(roundedRect: b, cornerRadius: 6), with: .color(Color(.systemBackground).opacity(0.92))); ctx.draw(t, in: b.insetBy(dx: 6, dy: 3))
    }
    private func zoom(_ f: CGFloat, _ a: CGPoint) {
        let n = min(max(scale * f, 0.03), 8), k = n / scale
        offset = CGSize(width: a.x - (a.x - offset.width) * k, height: a.y - (a.y - offset.height) * k); scale = n
    }
    private func frame(_ r: CGRect, _ maxScale: CGFloat = 6) {
        guard size.width > 0, !r.isNull else { return }
        let top: CGFloat = 100, h = max(120, size.height * (1 - min(panel, 0.6)) - top - 16), w = size.width - 28
        scale = min(w / max(r.width, 1), h / max(r.height, 1), maxScale)
        offset = CGSize(width: size.width / 2 - r.midX * scale, height: top + h / 2 - r.midY * scale)
    }
    private func fit() { frame(framed.compactMap { store.data.halls[$0]?.rect }.reduce(.null) { $0.union($1) }) }
    private func tap(_ p: CGPoint) {
        guard scale > 0 else { return }
        let w = CGPoint(x: (p.x - offset.width) / scale, y: (p.y - offset.height) / scale)
        let near = stops.compactMap { s in store.loc(store.ex(s.n)).flatMap { l in halls.contains(l.hall) ? (s, hypot(l.c.x - w.x, l.c.y - w.y) * scale) : nil } }.filter { $0.1 < 18 }.min { $0.1 < $1.1 }
        if let near { sel = near.0.id; return }
        for h in halls {
            guard let H = store.data.halls[h], H.rect.contains(w) else { continue }
            if scale < 0.2, let i = venues[venue].halls.firstIndex(where: { $0.0 != "전체" && $0.1.contains(h) }), i != hall { hall = i; withAnimation(.snappy) { fit() }; return }
            if let b = H.booths.first(where: { $0.rect.contains(w) && $0.ex >= 0 }), b.ex < store.data.exNames.count { sel = norm(store.data.exNames[b.ex]); return }
        }
        sel = nil
    }
    private func show(_ id: String) {
        guard let l = store.loc(store.ex(id)), let v = venues.firstIndex(where: { $0.halls.contains { $0.1.contains(l.hall) } }) else { sel = id; store.say("부스 번호가 없어서 지도에 표시 못 해 · " + store.place(store.ex(id))); return }
        sel = id
        let i = venues[v].halls.firstIndex { $0.0 != "전체" && $0.1.contains(l.hall) } ?? 0
        if panel > 0.6 { panel = 0.46 }
        withAnimation(.snappy) { venue = v; hall = i; frame(l.rect.insetBy(dx: -52, dy: -52)) }
    }
    private func openFocus() {
        guard store.ready, let f = store.focus else { return }
        if let d = store.dayOf(f), d != day { day = d }
        store.focus = nil
        DispatchQueue.main.async { show(f) }
    }
    private func showDay() {
        if let l = stops.first(where: { !store.isSeen($0.id) }).flatMap({ store.loc(store.ex($0.n)) }), let v = venues.firstIndex(where: { $0.halls.contains { $0.1.contains(l.hall) } }) { venue = v; hall = 0 }
        withAnimation(.snappy) { fit() }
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
                    Button("\(dayLabel(d)) \(n)") { day = d }.font(.subheadline.weight(.semibold)).padding(.horizontal, 11).padding(.vertical, 6).buttonStyle(.plain)
                        .foregroundStyle(day == d ? .white : .primary).background(day == d ? dayColor(d) : Color(.tertiarySystemFill), in: Capsule())
                }
                Spacer(minLength: 0)
                if !stops.isEmpty { Button(selecting ? "완료" : "선택") { withAnimation { selecting.toggle() }; picked = [] }.fixedSize() }
            }.padding(.horizontal, 16).padding(.bottom, 8)
            HStack { Image(systemName: "magnifyingglass").foregroundStyle(.secondary); TextField("기업 찾아서 바로 넣기", text: $query, onEditingChanged: { if $0 { withAnimation(.snappy) { panel = 0.86 } } }).autocorrectionDisabled(); if !query.isEmpty { Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) } } }
                .padding(.horizontal, 12).padding(.vertical, 8).background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10)).padding(.horizontal, 16)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) { if query.isEmpty { route } else { results } }.padding(.bottom, 16)
            }.scrollDismissesKeyboard(.immediately)
            if selecting { BulkBar(picked: $picked, visible: stops.map(\.id)) }
        }
        .frame(height: H * panel).frame(maxWidth: .infinity)
        .background(Color(.systemBackground), in: UnevenRoundedRectangle(topLeadingRadius: 18, topTrailingRadius: 18)).shadow(color: .black.opacity(0.12), radius: 10, y: -2)
    }
    @ViewBuilder private var route: some View {
        if let s = sel, store.dayOf(s) != day { row(store.ex(s), nil).background(Color.red.opacity(0.07)); Divider() }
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
        ForEach(hits) { row($0, nil) }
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
        .onTapGesture { if selecting && i != nil { if picked.remove(e.id) == nil { picked.insert(e.id) } } else if sel == e.id { detail = e } else { show(e.id) } }
        .contextMenu { Button("정보 보기") { detail = e }; if i != nil { Button("미정으로") { store.assign([e.id], to: "pool") }; Button("동선에서 빼기", role: .destructive) { store.assign([e.id], to: nil) } } }
    }
}
