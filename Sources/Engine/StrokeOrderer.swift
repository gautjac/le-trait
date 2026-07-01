import Foundation

/// Orders and joins many separate contours into as few pen-down strokes as
/// possible — ideally one continuous line, the app's signature.
///
/// This is the classic "connect the contours" move a pen plotter wants: keep the
/// pen down, minimize travel. We greedily chain contours end-to-end by nearest
/// endpoint (with flipping), then bridge the small jumps between chains with
/// straight connector segments so the whole drawing becomes a single path.
enum StrokeOrderer {

    /// Stitch `strokes` into one continuous stroke where geometrically sensible.
    /// Contours are first opened (a closed loop becomes an open run that returns
    /// to its start), then greedily chained nearest-endpoint-first, and finally
    /// the chain gaps are welded so the export is a single `d=` path.
    static func stitch(_ strokes: [Stroke]) -> [Stroke] {
        // Open each contour into a point-run. A closed loop is emitted as its
        // points plus a return to the first point, so the pen traces the whole
        // outline and lands back where it can hop to the next contour.
        let runs: [[Pt]] = strokes.compactMap { s in
            guard s.points.count >= 2 else { return nil }
            if s.closed, let first = s.points.first {
                return s.points + [first]
            }
            return s.points
        }
        guard runs.count > 1 else {
            return runs.isEmpty ? [] : [Stroke(points: runs[0], closed: false)]
        }

        var used = [Bool](repeating: false, count: runs.count)

        // Start from the run with the top-left-most start point for determinism.
        var startIdx = 0
        var best = Double.greatestFiniteMagnitude
        for (i, r) in runs.enumerated() {
            guard let f = r.first else { continue }
            let score = f.x + f.y
            if score < best { best = score; startIdx = i }
        }

        var chain: [Pt] = runs[startIdx]
        used[startIdx] = true
        var remaining = runs.count - 1

        while remaining > 0 {
            guard let tail = chain.last else { break }
            var bestIdx = -1
            var bestFlip = false
            var bestDist = Double.greatestFiniteMagnitude
            for i in runs.indices where !used[i] {
                let r = runs[i]
                guard let head = r.first, let end = r.last else { continue }
                let dHead = tail.distance(to: head)
                if dHead < bestDist { bestDist = dHead; bestIdx = i; bestFlip = false }
                let dTail = tail.distance(to: end)
                if dTail < bestDist { bestDist = dTail; bestIdx = i; bestFlip = true }
            }
            guard bestIdx >= 0 else { break }
            used[bestIdx] = true
            remaining -= 1
            var next = runs[bestIdx]
            if bestFlip { next.reverse() }
            // Weld: append the connector jump implicitly by continuing the point
            // list. The straight line from tail → next.first becomes a visible
            // connector segment (the plotter draws it; that's the trade for one
            // continuous line). Skip a duplicate coincident point.
            if let nf = next.first, nf.distance(to: tail) < 0.001 {
                chain.append(contentsOf: next.dropFirst())
            } else {
                chain.append(contentsOf: next)
            }
        }

        return [Stroke(points: chain, closed: false)]
    }
}
