import Foundation
import CoreGraphics

/// Lightweight 2D geometry for the line-tracing engine. Coordinates live in
/// processing-pixel space unless a name says otherwise.
struct Pt: Hashable, Sendable {
    var x: Double
    var y: Double
    init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    init(_ x: Int, _ y: Int) { self.x = Double(x); self.y = Double(y) }

    static func - (a: Pt, b: Pt) -> Pt { Pt(a.x - b.x, a.y - b.y) }
    static func + (a: Pt, b: Pt) -> Pt { Pt(a.x + b.x, a.y + b.y) }
    static func * (a: Pt, k: Double) -> Pt { Pt(a.x * k, a.y * k) }

    var length: Double { (x * x + y * y).squareRoot() }
    func distance(to o: Pt) -> Double { (self - o).length }
    var cg: CGPoint { CGPoint(x: x, y: y) }
}

/// A single traced stroke — an ordered run of points, open or closed. This is
/// the atom the plotter, embroidery machine or tattoo stencil follows.
struct Stroke: Sendable, Equatable {
    var points: [Pt]
    var closed: Bool

    var pointCount: Int { points.count }

    /// Total pen-down travel length in pixels (perimeter for a closed loop).
    var length: Double {
        guard points.count > 1 else { return 0 }
        var total = 0.0
        for i in 1..<points.count { total += points[i].distance(to: points[i - 1]) }
        if closed, let first = points.first, let last = points.last {
            total += last.distance(to: first)
        }
        return total
    }

    var first: Pt? { points.first }
    var last: Pt? { closed ? points.first : points.last }
}

enum Geometry {
    /// Ramer–Douglas–Peucker simplification. `epsilon` is in pixels; larger =
    /// fewer points = more plotter-friendly. Endpoints are always kept.
    static func simplify(_ pts: [Pt], epsilon: Double) -> [Pt] {
        guard pts.count > 2, epsilon > 0 else { return pts }
        var keep = [Bool](repeating: false, count: pts.count)
        keep[0] = true
        keep[pts.count - 1] = true
        rdp(pts, 0, pts.count - 1, epsilon, &keep)
        return zip(pts, keep).compactMap { $1 ? $0 : nil }
    }

    private static func rdp(_ pts: [Pt], _ i: Int, _ j: Int, _ eps: Double, _ keep: inout [Bool]) {
        guard j > i + 1 else { return }
        let a = pts[i], b = pts[j]
        let ab = b - a
        let abLen = ab.length
        var maxD = 0.0
        var idx = -1
        for k in (i + 1)..<j {
            let p = pts[k]
            let d: Double
            if abLen < 1e-9 {
                d = p.distance(to: a)
            } else {
                d = abs(ab.x * (a.y - p.y) - (a.x - p.x) * ab.y) / abLen
            }
            if d > maxD { maxD = d; idx = k }
        }
        if maxD > eps, idx >= 0 {
            keep[idx] = true
            rdp(pts, i, idx, eps, &keep)
            rdp(pts, idx, j, eps, &keep)
        }
    }

    /// Chaikin corner-cutting smoothing. `iterations` rounds, preserving
    /// closedness — softens the technical-pen line without losing the shape.
    static func chaikin(_ pts: [Pt], closed: Bool, iterations: Int) -> [Pt] {
        guard iterations > 0, pts.count >= 3 else { return pts }
        var cur = pts
        for _ in 0..<iterations {
            var out: [Pt] = []
            out.reserveCapacity(cur.count * 2)
            let n = cur.count
            let end = closed ? n : n - 1
            if !closed { out.append(cur[0]) }
            for i in 0..<end {
                let a = cur[i]
                let b = cur[(i + 1) % n]
                out.append(Pt(a.x * 0.75 + b.x * 0.25, a.y * 0.75 + b.y * 0.25))
                out.append(Pt(a.x * 0.25 + b.x * 0.75, a.y * 0.25 + b.y * 0.75))
            }
            if !closed { out.append(cur[n - 1]) }
            cur = out
        }
        return cur
    }

    /// Polyline path length in pixels (open path — no wrap).
    static func polylineLength(_ pts: [Pt]) -> Double {
        guard pts.count > 1 else { return 0 }
        var total = 0.0
        for i in 1..<pts.count { total += pts[i].distance(to: pts[i - 1]) }
        return total
    }
}
