import SwiftUI

/// 부스를 벽으로 보고 통로로 걷는 거리와 길을 계산. 통로 없이 붙어 그려진 구역은 비싸게 통과
@MainActor final class Walker {
    private struct Grid { let w: Int, h: Int; let r: CGRect; let own: [Int32] }
    private struct Found { var d: [Int32]; var cell: [Int: Int] = [:]; var cost: [Int: Int] = [:] }
    private let cell: CGFloat = 6
    private let wall = 20
    private var grids: [String: Grid] = [:]
    private var dist: [String: [Int: Int]] = [:]
    private var lines: [String: [CGPoint]] = [:]

    private func span(_ a: CGFloat, _ b: CGFloat, _ o: CGFloat, _ n: Int) -> ClosedRange<Int> {
        let lo = Int(((a - o) / cell - 0.5).rounded(.up)), hi = Int(((b - o) / cell - 0.5).rounded(.down))
        if lo > hi { let m = min(max(Int((((a + b) / 2 - o) / cell).rounded(.down)), 0), n - 1); return m...m }
        let l = min(max(lo, 0), n - 1)
        return l...max(l, min(hi, n - 1))
    }
    private func grid(_ H: Hall) -> Grid {
        if let g = grids[H.id] { return g }
        let r = H.booths.map(\.rect).reduce(CGRect.null) { $0.union($1) }.insetBy(dx: -36, dy: -36)
        let w = max(1, Int((r.width / cell).rounded(.up))), h = max(1, Int((r.height / cell).rounded(.up)))
        var own = [Int32](repeating: -1, count: w * h)
        for (i, b) in H.booths.enumerated() {
            for y in span(b.rect.minY, b.rect.maxY, r.minY, h) { for x in span(b.rect.minX, b.rect.maxX, r.minX, w) { own[y * w + x] = Int32(i) } }
        }
        let g = Grid(w: w, h: h, r: r, own: own)
        grids[H.id] = g
        return g
    }
    private func cells(_ g: Grid, _ b: CGRect) -> [Int] {
        var out: [Int] = []
        for y in span(b.minY, b.maxY, g.r.minY, g.h) { for x in span(b.minX, b.maxX, g.r.minX, g.w) { out.append(y * g.w + x) } }
        return out
    }
    private func around(_ k: Int, _ g: Grid) -> [Int] {
        var a: [Int] = []
        let x = k % g.w
        if x > 0 { a.append(k - 1) }
        if x < g.w - 1 { a.append(k + 1) }
        if k >= g.w { a.append(k - g.w) }
        if k + g.w < g.own.count { a.append(k + g.w) }
        return a
    }
    /// i 부스에서 to 부스들까지. 다 닿으면 멈춤
    private func search(_ g: Grid, _ H: Hall, _ i: Int, _ to: [Int]) -> Found {
        var f = Found(d: [Int32](repeating: Int32.max, count: g.own.count))
        var goal = [Int32](repeating: -1, count: g.own.count)
        for t in to where t != i { for c in cells(g, H.booths[t].rect) { goal[c] = Int32(t) } }
        var box = [[Int]](repeating: [], count: wall + 1)
        for c in cells(g, H.booths[i].rect) { f.d[c] = 0; box[0].append(c) }
        let need = Set(to.filter { $0 != i }).count
        var cur = 0, idle = 0
        while f.cost.count < need && idle <= wall {
            let b = cur % (wall + 1)
            guard let k = box[b].popLast() else { idle += 1; cur += 1; continue }
            idle = 0
            if Int(f.d[k]) != cur { continue }
            for m in around(k, g) {
                let t = Int(goal[m])
                if t >= 0 && f.cost[t] == nil { f.cost[t] = cur + 1; f.cell[t] = k }
                let n = cur + (g.own[m] < 0 ? 1 : wall)
                if n < Int(f.d[m]) { f.d[m] = Int32(n); box[n % (wall + 1)].append(m) }
            }
        }
        return f
    }
    private func key(_ a: Int, _ b: Int) -> Int { min(a, b) * 100_000 + max(a, b) }
    private func matrix(_ H: Hall, _ ix: [Int]) -> [[Int]] {
        let g = grid(H)
        var memo = dist[H.id] ?? [:]
        for (a, i) in ix.enumerated() {
            let miss = ix.dropFirst(a + 1).filter { $0 != i && memo[key(i, $0)] == nil }
            if miss.isEmpty { continue }
            let r = search(g, H, i, miss)
            for j in miss { memo[key(i, j)] = r.cost[j] ?? 9_999 }
        }
        dist[H.id] = memo
        return ix.map { i in ix.map { j in i == j ? 0 : memo[key(i, j)] ?? 9_999 } }
    }
    /// 가장 덜 걷는 순서. start는 ix 안에서의 자리
    func order(_ H: Hall, _ ix: [Int], start: Int? = nil) -> [Int] {
        let n = ix.count
        if n < 2 { return Array(0..<n) }
        let D = matrix(H, ix)
        var tries: [Int] = []
        if let s = start { tries = [s] } else {
            let byX = (0..<n).sorted { H.booths[ix[$0]].rect.midX < H.booths[ix[$1]].rect.midX }
            let k = min(n, n > 80 ? 3 : 8)
            for q in 0..<k { tries.append(byX[q * (n - 1) / (k - 1)]) }
        }
        var best = Array(0..<n), low = Int.max
        for s in tries {
            var p = [s], rest = Array(0..<n)
            rest.remove(at: s)
            while !rest.isEmpty {
                let row = D[p[p.count - 1]]
                var at = 0
                for q in 1..<max(rest.count, 1) where row[rest[q]] < row[rest[at]] { at = q }
                p.append(rest.remove(at: at))
            }
            improve(&p, D)
            var sum = 0
            for q in 1..<n { sum += D[p[q - 1]][p[q]] }
            if sum < low { low = sum; best = p }
        }
        return best
    }
    /// 꼬인 구간 뒤집기, 한 곳 옮기기를 더 줄지 않을 때까지. 첫 곳은 고정
    private func improve(_ p: inout [Int], _ D: [[Int]]) {
        let n = p.count
        if n < 3 { return }
        for _ in 0..<40 {
            var better = false
            for i in 1..<(n - 1) {
                for j in (i + 1)..<n {
                    let a = p[i - 1], b = p[i], c = p[j]
                    var g = D[a][c] - D[a][b]
                    if j + 1 < n { g += D[b][p[j + 1]] - D[c][p[j + 1]] }
                    if g < 0 { p[i...j].reverse(); better = true }
                }
            }
            for i in 1..<n {
                let a = p[i - 1], x = p[i]
                var low = D[a][x]
                if i + 1 < n { low += D[x][p[i + 1]] - D[a][p[i + 1]] }
                var spot = -1
                for j in 0..<n where j != i && j != i - 1 {
                    let u = p[j]
                    var add = D[u][x]
                    if j + 1 < n { add += D[x][p[j + 1]] - D[u][p[j + 1]] }
                    if add < low { low = add; spot = j }
                }
                if spot >= 0 { p.remove(at: i); p.insert(x, at: spot < i ? spot + 1 : spot); better = true }
            }
            if !better { return }
        }
    }
    /// 지도에 그릴 길
    func line(_ H: Hall, _ a: Int, _ b: Int) -> [CGPoint] {
        guard a != b, H.booths.indices.contains(a), H.booths.indices.contains(b) else { return [] }
        let k = "\(H.id)|\(a)|\(b)"
        if let l = lines[k] { return l }
        let g = grid(H), r = search(g, H, a, [b])
        func mid(_ i: Int) -> CGPoint { CGPoint(x: H.booths[i].rect.midX, y: H.booths[i].rect.midY) }
        var path: [Int] = []
        if var c = r.cell[b] {
            path = [c]
            var step = 0
            while r.d[c] > 0 && path.count < 5_000 {
                let cost = Int32(g.own[c] < 0 ? 1 : wall), want = r.d[c] - cost
                let from = around(c, g).filter { r.d[$0] == want }
                // 되도록 가던 방향 그대로
                guard let q = from.first(where: { $0 - c == step }) ?? from.first else { break }
                step = q - c; c = q; path.append(c)
            }
        }
        var pts = [mid(a)]
        for c in path.reversed() { pts.append(CGPoint(x: g.r.minX + (CGFloat(c % g.w) + 0.5) * cell, y: g.r.minY + (CGFloat(c / g.w) + 0.5) * cell)) }
        pts.append(mid(b))
        var out: [CGPoint] = []
        for q in pts {
            if out.count > 1 {
                let u = out[out.count - 2], v = out[out.count - 1]
                let turn = (v.x - u.x) * (q.y - v.y) - (v.y - u.y) * (q.x - v.x)
                if abs(turn) < 0.01 { out.removeLast() }
            }
            out.append(q)
        }
        lines[k] = out
        return out
    }
}
