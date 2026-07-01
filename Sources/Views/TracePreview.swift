import SwiftUI

/// Renders the traced strokes as clean vector line art on the chosen paper. Uses
/// SwiftUI `Canvas` so it's crisp at any zoom and cheap to redraw as you tune.
struct TracePreview: View {
    let result: TraceResult
    let paper: Color
    let ink: Color
    let strokeWeight: Double
    /// 0…1 pen-progress for the draw-on animation. 1 = fully drawn.
    var progress: Double = 1.0

    var body: some View {
        Canvas { ctx, size in
            // Paper.
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(paper))

            guard result.width > 0, result.height > 0, !result.strokes.isEmpty else { return }

            // Aspect-fit the pixel space into the view with a small inset.
            let inset: CGFloat = 16
            let availW = size.width - inset * 2
            let availH = size.height - inset * 2
            let s = min(availW / CGFloat(result.width), availH / CGFloat(result.height))
            let artW = CGFloat(result.width) * s
            let artH = CGFloat(result.height) * s
            let offX = inset + (availW - artW) / 2
            let offY = inset + (availH - artH) / 2

            @inline(__always) func map(_ p: Pt) -> CGPoint {
                CGPoint(x: CGFloat(p.x) * s + offX, y: CGFloat(p.y) * s + offY)
            }

            let shading = GraphicsContext.Shading.color(ink)
            let style = StrokeStyle(lineWidth: CGFloat(strokeWeight), lineCap: .round, lineJoin: .round)

            if progress >= 0.999 {
                var path = Path()
                for stroke in result.strokes where stroke.points.count >= 2 {
                    path.move(to: map(stroke.points[0]))
                    for p in stroke.points.dropFirst() { path.addLine(to: map(p)) }
                    if stroke.closed { path.closeSubpath() }
                }
                ctx.stroke(path, with: shading, style: style)
            } else {
                // Draw-on: reveal strokes up to the cumulative-length fraction.
                let total = result.strokes.reduce(0.0) { $0 + $1.length }
                let target = total * progress
                var drawn = 0.0
                for stroke in result.strokes where stroke.points.count >= 2 {
                    if drawn >= target { break }
                    var path = Path()
                    path.move(to: map(stroke.points[0]))
                    var acc = drawn
                    var last = stroke.points[0]
                    var completed = true
                    for p in stroke.points.dropFirst() {
                        let seg = p.distance(to: last)
                        if acc + seg > target {
                            let frac = (target - acc) / max(seg, 0.0001)
                            let ix = last.x + (p.x - last.x) * frac
                            let iy = last.y + (p.y - last.y) * frac
                            path.addLine(to: map(Pt(ix, iy)))
                            completed = false
                            break
                        }
                        path.addLine(to: map(p))
                        acc += seg
                        last = p
                    }
                    if completed, stroke.closed { path.closeSubpath() }
                    ctx.stroke(path, with: shading, style: style)
                    drawn += stroke.length
                }
            }
        }
    }
}
