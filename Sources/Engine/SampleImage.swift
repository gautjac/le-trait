import Foundation
import CoreGraphics
import CoreText
import UIKit

/// A built-in source image so trace → tune → SVG-export is fully demoable the
/// instant the app opens — no camera or photothèque required. It's drawn to be
/// *interesting to contour*: a portrait-ish still life with tonal shapes, a few
/// overlapping forms, and some fine detail so the tracer has ridges to find.
enum SampleImage {

    static func make(width w: Int = 1100, height h: Int = 1400) -> UIImage? {
        let space = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        let W = Double(w), H = Double(h)

        // Cartridge-paper wash background (light warm grey).
        ctx.setFillColor(red: 0.90, green: 0.88, blue: 0.83, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))

        // A soft radial vignette gives the tracer tonal contours to bite on.
        if let grad = CGGradient(colorsSpace: space,
                                 colors: [
                                    CGColor(red: 0.98, green: 0.97, blue: 0.94, alpha: 1),
                                    CGColor(red: 0.62, green: 0.60, blue: 0.55, alpha: 1),
                                 ] as CFArray,
                                 locations: [0, 1]) {
            ctx.drawRadialGradient(grad,
                                   startCenter: CGPoint(x: W * 0.5, y: H * 0.58), startRadius: 0,
                                   endCenter: CGPoint(x: W * 0.5, y: H * 0.58), endRadius: W * 0.75,
                                   options: [])
        }

        // --- A vase (bottle) silhouette. ---
        ctx.setFillColor(red: 0.16, green: 0.14, blue: 0.13, alpha: 1)
        let vase = CGMutablePath()
        let cx = W * 0.5
        vase.move(to: CGPoint(x: cx - W * 0.055, y: H * 0.32))
        vase.addLine(to: CGPoint(x: cx - W * 0.055, y: H * 0.44))
        vase.addCurve(to: CGPoint(x: cx - W * 0.16, y: H * 0.66),
                      control1: CGPoint(x: cx - W * 0.15, y: H * 0.50),
                      control2: CGPoint(x: cx - W * 0.17, y: H * 0.56))
        vase.addCurve(to: CGPoint(x: cx, y: H * 0.80),
                      control1: CGPoint(x: cx - W * 0.15, y: H * 0.76),
                      control2: CGPoint(x: cx - W * 0.08, y: H * 0.80))
        vase.addCurve(to: CGPoint(x: cx + W * 0.16, y: H * 0.66),
                      control1: CGPoint(x: cx + W * 0.08, y: H * 0.80),
                      control2: CGPoint(x: cx + W * 0.15, y: H * 0.76))
        vase.addCurve(to: CGPoint(x: cx + W * 0.055, y: H * 0.44),
                      control1: CGPoint(x: cx + W * 0.17, y: H * 0.56),
                      control2: CGPoint(x: cx + W * 0.15, y: H * 0.50))
        vase.addLine(to: CGPoint(x: cx + W * 0.055, y: H * 0.32))
        vase.closeSubpath()
        ctx.addPath(vase)
        ctx.fillPath()

        // Highlight on the vase (a lighter shape → an inner contour).
        ctx.setFillColor(red: 0.55, green: 0.53, blue: 0.50, alpha: 1)
        ctx.fillEllipse(in: CGRect(x: cx - W * 0.09, y: H * 0.56, width: W * 0.06, height: H * 0.14))

        // --- Two stems + leaves rising out of the vase. ---
        ctx.setStrokeColor(red: 0.12, green: 0.11, blue: 0.10, alpha: 1)
        ctx.setLineWidth(CGFloat(W * 0.012))
        ctx.setLineCap(.round)
        for (dx, curl) in [(-0.02, -1.0), (0.03, 1.0), (0.0, 0.2)] {
            ctx.beginPath()
            ctx.move(to: CGPoint(x: cx + W * dx, y: H * 0.36))
            ctx.addCurve(to: CGPoint(x: cx + W * (dx + curl * 0.14), y: H * 0.12),
                         control1: CGPoint(x: cx + W * dx, y: H * 0.26),
                         control2: CGPoint(x: cx + W * (dx + curl * 0.16), y: H * 0.20))
            ctx.strokePath()
        }

        // Leaf blobs (dark on light → crisp closed contours).
        ctx.setFillColor(red: 0.14, green: 0.13, blue: 0.11, alpha: 1)
        for (lx, ly, rw, rh) in [
            (0.40, 0.20, 0.10, 0.05),
            (0.60, 0.16, 0.09, 0.045),
            (0.52, 0.10, 0.07, 0.04),
        ] as [(Double, Double, Double, Double)] {
            ctx.saveGState()
            ctx.translateBy(x: CGFloat(W * lx), y: CGFloat(H * ly))
            ctx.rotate(by: CGFloat(lx * 3))
            ctx.fillEllipse(in: CGRect(x: -W * rw / 2, y: -H * rh / 2, width: W * rw, height: H * rh))
            ctx.restoreGState()
        }

        // --- Table line + cast shadow (a long horizontal contour). ---
        ctx.setFillColor(red: 0.30, green: 0.28, blue: 0.25, alpha: 0.55)
        ctx.fillEllipse(in: CGRect(x: cx - W * 0.28, y: H * 0.79, width: W * 0.56, height: H * 0.045))
        ctx.setStrokeColor(red: 0.20, green: 0.19, blue: 0.17, alpha: 1)
        ctx.setLineWidth(CGFloat(W * 0.006))
        ctx.beginPath()
        ctx.move(to: CGPoint(x: 0, y: H * 0.80))
        ctx.addLine(to: CGPoint(x: W, y: H * 0.80))
        ctx.strokePath()

        // Title plate — letterforms give the tracer counters to trace.
        let title = "LE TRAIT"
        let font = CTFontCreateWithName("HelveticaNeue-Bold" as CFString, CGFloat(W * 0.10), nil)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: CGColor(red: 0.12, green: 0.11, blue: 0.10, alpha: 1),
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: title, attributes: attrs))
        let bounds = CTLineGetBoundsWithOptions(line, .useOpticalBounds)
        ctx.textPosition = CGPoint(x: (W - Double(bounds.width)) / 2, y: H * 0.87)
        CTLineDraw(line, ctx)

        guard let cg = ctx.makeImage() else { return nil }
        return UIImage(cgImage: cg)
    }
}
