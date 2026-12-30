import SwiftUI

/// 지도 확대·이동. 손가락 따라 바로 움직이고, 놓으면 미끄러지다 멈춤
@MainActor final class MapCamera: NSObject, ObservableObject {
    @Published private(set) var scale: CGFloat = 0
    @Published private(set) var offset = CGSize.zero
    var size = CGSize.zero
    var inset = UIEdgeInsets.zero
    var world = CGRect.null
    private(set) var fitScale: CGFloat = 0.2
    private(set) var homeScale: CGFloat = 0.2
    private var link: CADisplayLink?
    private var step: ((CFTimeInterval) -> Bool)?
    private var last: CFTimeInterval = 0

    var tf: CGAffineTransform { CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: offset.width, ty: offset.height) }
    var zoomed: CGFloat { scale / max(homeScale, 0.0001) }
    func point(_ p: CGPoint) -> CGPoint { CGPoint(x: (p.x - offset.width) / scale, y: (p.y - offset.height) / scale) }
    private var area: CGRect { CGRect(x: inset.left, y: inset.top, width: max(80, size.width - inset.left - inset.right), height: max(80, size.height - inset.top - inset.bottom)) }

    private func target(_ r: CGRect, _ most: CGFloat) -> (CGFloat, CGSize) {
        let a = area, s = min(a.width / max(r.width, 1), a.height / max(r.height, 1), most)
        return (s, CGSize(width: a.midX - r.midX * s, height: a.midY - r.midY * s))
    }
    func show(_ r: CGRect, max most: CGFloat = 8, animated: Bool) {
        guard size.width > 0, !r.isNull else { return }
        if !world.isNull { fitScale = target(world, 8).0 }
        let (s, o) = target(r, most)
        if animated && scale > 0 { fly(s, o) } else { stop(); scale = s; offset = o }
    }
    /// 카드나 층 버튼에 가려지면 보이는 데로 살짝 옮김
    func reveal(_ w: CGRect) {
        let r = w.applying(tf), a = area
        func shift(_ lo: CGFloat, _ hi: CGFloat, _ from: CGFloat, _ to: CGFloat) -> CGFloat {
            hi - lo > to - from ? (from + to) / 2 - (lo + hi) / 2 : lo < from ? from - lo : hi > to ? to - hi : 0
        }
        let dx = shift(r.minX, r.maxX, a.minX, a.maxX), dy = shift(r.minY, r.maxY, a.minY - 30, a.maxY)
        if abs(dx) + abs(dy) > 1 { fly(scale, CGSize(width: offset.width + dx, height: offset.height + dy)) }
    }
    /// 처음 보이는 크기: 화면을 채움. 아주 긴 건물은 전체의 2.6배까지만
    func home(at c: CGPoint?, animated: Bool) {
        guard size.width > 0, !world.isNull else { return }
        let a = area
        fitScale = target(world, 8).0
        let s = min(max(a.width / world.width, a.height / world.height), fitScale * 2.6), p = c ?? CGPoint(x: world.midX, y: world.midY)
        homeScale = s
        func place(_ mid: CGFloat, _ lo: CGFloat, _ hi: CGFloat, _ from: CGFloat, _ to: CGFloat, _ at: CGFloat) -> CGFloat {
            (hi - lo) * s <= to - from ? mid - (lo + hi) / 2 * s : min(max(mid - at * s, to - hi * s), from - lo * s)
        }
        let o = CGSize(width: place(a.midX, world.minX, world.maxX, a.minX, a.maxX, p.x), height: place(a.midY, world.minY, world.maxY, a.minY, a.maxY, p.y))
        if animated && scale > 0 { fly(s, o) } else { stop(); scale = s; offset = o }
    }
    func fit(animated: Bool) { show(world, animated: animated) }
    func fly(_ s1: CGFloat, _ o1: CGSize) {
        let s0 = scale, o0 = offset, time = 0.42
        var t = 0.0
        run { [weak self] dt in
            guard let self else { return false }
            t = min(1, t + dt / time)
            let e = CGFloat(1 - pow(1 - t, 3)), s = s0 * pow(s1 / s0, e)
            let k: CGFloat = abs(s1 - s0) > s0 * 0.02 ? (s - s0) / (s1 - s0) : e
            self.scale = t >= 1 ? s1 : s
            self.offset = t >= 1 ? o1 : CGSize(width: o0.width + (o1.width - o0.width) * k, height: o0.height + (o1.height - o0.height) * k)
            return t < 1
        }
    }
    private func around(_ f: CGFloat, _ a: CGPoint, _ lo: CGFloat, _ hi: CGFloat) -> (CGFloat, CGSize) {
        let n = min(max(scale * f, fitScale * lo), max(hi, fitScale)), k = n / max(scale, 0.0001)
        return (n, CGSize(width: a.x - (a.x - offset.width) * k, height: a.y - (a.y - offset.height) * k))
    }
    func pinch(_ f: CGFloat, _ a: CGPoint) { stop(); let z = around(f, a, 0.75, 14); scale = z.0; offset = z.1 }
    func zoom(_ f: CGFloat, _ a: CGPoint) { let z = around(f, a, 1, 10); if z.0 <= fitScale * 1.02 { fit(animated: true) } else { fly(z.0, z.1) } }
    func drag(_ d: CGPoint) { stop(); offset.width += d.x; offset.height += d.y; clamp() }
    /// 손 뗐을 때
    func release(_ v: CGPoint) {
        if scale < fitScale { fit(animated: true); return }
        var vx = v.x, vy = v.y
        guard hypot(vx, vy) > 60 else { return }
        run { [weak self] dt in
            guard let self else { return false }
            self.offset.width += vx * CGFloat(dt); self.offset.height += vy * CGFloat(dt)
            let k = CGFloat(pow(0.055, dt)); vx *= k; vy *= k
            self.clamp()
            return hypot(vx, vy) > 12
        }
    }
    /// 도면이 화면 밖으로 사라지지 않게
    private func clamp() {
        guard !world.isNull, scale > 0 else { return }
        let a = area
        offset.width = min(max(offset.width, a.midX - world.maxX * scale), a.midX - world.minX * scale)
        offset.height = min(max(offset.height, a.midY - world.maxY * scale), a.midY - world.minY * scale)
    }
    func stop() { link?.invalidate(); link = nil; step = nil }
    private func run(_ f: @escaping (CFTimeInterval) -> Bool) {
        stop(); step = f; last = CACurrentMediaTime()
        let l = CADisplayLink(target: self, selector: #selector(tick)); l.add(to: .main, forMode: .common); link = l
    }
    @objc private func tick() {
        let n = CACurrentMediaTime(), dt = min(n - last, 0.05); last = n
        if step?(dt) != true { stop() }
    }
}

struct MapGestures: UIViewRepresentable {
    let cam: MapCamera
    var edge = false
    let tap: (CGPoint) -> Void
    func makeCoordinator() -> C { C(cam) }
    func makeUIView(context: Context) -> UIView {
        let v = UIView(), c = context.coordinator
        v.backgroundColor = .clear
        v.isAccessibilityElement = true; v.accessibilityIdentifier = "map"; v.accessibilityLabel = "지도"
        let pan = UIPanGestureRecognizer(target: c, action: #selector(C.pan(_:))), pinch = UIPinchGestureRecognizer(target: c, action: #selector(C.pinch(_:)))
        let two = UITapGestureRecognizer(target: c, action: #selector(C.twice(_:))); two.numberOfTapsRequired = 2
        let out = UITapGestureRecognizer(target: c, action: #selector(C.zoomOut(_:))); out.numberOfTouchesRequired = 2
        let one = UITapGestureRecognizer(target: c, action: #selector(C.once(_:))); one.require(toFail: two)
        for g in [pan, pinch, two, out, one] as [UIGestureRecognizer] { g.delegate = c; v.addGestureRecognizer(g) }
        return v
    }
    func updateUIView(_ v: UIView, context: Context) { context.coordinator.tap = tap; context.coordinator.edge = edge; v.accessibilityValue = String(Int((cam.zoomed * 100).rounded())) }
    @MainActor final class C: NSObject, UIGestureRecognizerDelegate {
        let cam: MapCamera
        var tap: (CGPoint) -> Void = { _ in }
        var edge = false
        init(_ c: MapCamera) { cam = c }
        @objc func pan(_ g: UIPanGestureRecognizer) {
            if g.state == .began || g.state == .changed { cam.drag(g.translation(in: g.view)); g.setTranslation(.zero, in: g.view) }
            if g.state == .ended { cam.release(g.velocity(in: g.view)) }
        }
        @objc func pinch(_ g: UIPinchGestureRecognizer) {
            if g.state == .changed { cam.pinch(g.scale, g.location(in: g.view)); g.scale = 1 }
            if g.state == .ended { cam.release(.zero) }
        }
        @objc func twice(_ g: UITapGestureRecognizer) { cam.zoom(2.4, g.location(in: g.view)) }
        @objc func zoomOut(_ g: UITapGestureRecognizer) { cam.zoom(1 / 2.4, g.location(in: g.view)) }
        @objc func once(_ g: UITapGestureRecognizer) { tap(g.location(in: g.view)) }
        func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive t: UITouch) -> Bool { !(edge && g is UIPanGestureRecognizer && t.location(in: g.view).x < 28) }
        func gestureRecognizer(_ g: UIGestureRecognizer, shouldBeRequiredToFailBy o: UIGestureRecognizer) -> Bool { g is UIPanGestureRecognizer && o is UIPanGestureRecognizer && o.view !== g.view }
        func gestureRecognizer(_ a: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith b: UIGestureRecognizer) -> Bool {
            (a is UIPanGestureRecognizer && b is UIPinchGestureRecognizer) || (a is UIPinchGestureRecognizer && b is UIPanGestureRecognizer)
        }
    }
}
