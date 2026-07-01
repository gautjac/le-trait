import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import UIKit

enum PaperFormat: String, CaseIterable, Sendable, Identifiable {
    case a4, a5, letter, square20, square30

    var id: String { rawValue }

    /// Physical size in inches (width, height), portrait.
    var inches: (w: Double, h: Double) {
        switch self {
        case .a4:       return (8.27, 11.69)
        case .a5:       return (5.83, 8.27)
        case .letter:   return (8.5, 11.0)
        case .square20: return (7.87, 7.87)   // 20 cm
        case .square30: return (11.81, 11.81) // 30 cm
        }
    }

    var label: String {
        switch self {
        case .a4: return "A4"
        case .a5: return "A5"
        case .letter: return "Letter"
        case .square20: return "20 cm"
        case .square30: return "30 cm"
        }
    }
}

enum ExportFormat: String, CaseIterable, Sendable, Identifiable {
    case svg, png
    var id: String { rawValue }
    var utType: UTType { self == .svg ? .svg : .png }
    var ext: String { rawValue }
    var label: String { self == .svg ? "SVG" : "PNG" }
}

struct ExportResult: Sendable {
    var data: Data
    var filename: String
    var format: ExportFormat
}

/// Renders traced strokes to a proper plotter-ready `.svg` (path strings built by
/// hand) at true physical dimensions, plus a preview `.png`. Strokes arrive in
/// processing-pixel space; the exporter fits them into the chosen paper's
/// printable area while preserving aspect ratio.
enum TraitExporter {

    struct Options: Sendable {
        var format: ExportFormat = .svg
        var paper: PaperFormat = .a4
        var marginInches: Double = 0.5
        var strokeWeight: Double = 1.4
        var inkHex: String = "#141210"
        var paperHex: String = "#F4EFE4"
        var drawPaperRect: Bool = true
        var pngDPI: Double = 300
    }

    /// Compute the fit scale (px → SVG user units at 96 dpi) and offset that
    /// centers the artwork inside the printable area.
    private struct Fit {
        var scale: Double   // px → user units
        var offX: Double
        var offY: Double
        var pageW: Double   // full page in user units
        var pageH: Double
    }

    /// Fit in "user units" where 1 user unit == 1/`unitsPerInch` inch.
    private static func fit(_ pw: Int, _ ph: Int, _ o: Options, unitsPerInch: Double) -> Fit {
        let (piW, piH) = o.paper.inches
        let pageW = piW * unitsPerInch
        let pageH = piH * unitsPerInch
        let m = o.marginInches * unitsPerInch
        let availW = pageW - 2 * m
        let availH = pageH - 2 * m
        let s = min(availW / Double(pw), availH / Double(ph))
        let artW = Double(pw) * s
        let artH = Double(ph) * s
        let offX = m + (availW - artW) / 2
        let offY = m + (availH - artH) / 2
        return Fit(scale: s, offX: offX, offY: offY, pageW: pageW, pageH: pageH)
    }

    static func export(_ result: TraceResult, title: String, options: Options) -> ExportResult? {
        switch options.format {
        case .svg: return exportSVG(result, title: title, options: options)
        case .png: return exportPNG(result, title: title, options: options)
        }
    }

    // MARK: - SVG

    static func exportSVG(_ result: TraceResult, title: String, options o: Options) -> ExportResult? {
        // 96 user units per inch = CSS px; cutters & plotters read the width/height
        // in physical units so we also stamp mm on the <svg>.
        let f = fit(result.width, result.height, o, unitsPerInch: 96.0)
        let (piW, piH) = o.paper.inches
        let mmW = piW * 25.4
        let mmH = piH * 25.4

        var svg = """
        <?xml version="1.0" encoding="UTF-8"?>
        <svg xmlns="http://www.w3.org/2000/svg" version="1.1" \
        width="\(fmt(mmW))mm" height="\(fmt(mmH))mm" \
        viewBox="0 0 \(fmt(f.pageW)) \(fmt(f.pageH))">
        <title>\(xmlEscape(title))</title>
        <desc>Traced with Le Trait — single-line contour drawing.</desc>

        """

        if o.drawPaperRect {
            svg += "<rect x=\"0\" y=\"0\" width=\"\(fmt(f.pageW))\" height=\"\(fmt(f.pageH))\" fill=\"\(o.paperHex)\"/>\n"
        }

        let d = pathData(result.strokes, scale: f.scale, offX: f.offX, offY: f.offY)
        svg += "<path d=\"\(d)\" fill=\"none\" stroke=\"\(o.inkHex)\" "
        svg += "stroke-width=\"\(fmt(o.strokeWeight))\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/>\n"
        svg += "</svg>\n"

        guard let data = svg.data(using: .utf8) else { return nil }
        return ExportResult(data: data, filename: "\(slug(title)).svg", format: .svg)
    }

    /// Build the `d=` string by hand. Each stroke is one `M … L … [Z]` subpath.
    static func pathData(_ strokes: [Stroke], scale: Double, offX: Double, offY: Double) -> String {
        var d = ""
        for s in strokes where s.points.count >= 2 {
            var first = true
            for p in s.points {
                let x = p.x * scale + offX
                let y = p.y * scale + offY
                if first {
                    d += "M \(fmt(x)) \(fmt(y))"
                    first = false
                } else {
                    d += " L \(fmt(x)) \(fmt(y))"
                }
            }
            if s.closed { d += " Z" }
            d += " "
        }
        return d.trimmingCharacters(in: .whitespaces)
    }

    // MARK: - PNG

    static func exportPNG(_ result: TraceResult, title: String, options o: Options) -> ExportResult? {
        let f = fit(result.width, result.height, o, unitsPerInch: o.pngDPI)
        let W = max(1, Int(f.pageW.rounded()))
        let H = max(1, Int(f.pageH.rounded()))
        guard let cg = renderCG(result, width: W, height: H,
                                scale: f.scale, offX: f.offX, offY: f.offY,
                                strokeWeight: o.strokeWeight * (o.pngDPI / 96.0),
                                ink: color(o.inkHex), paper: o.drawPaperRect ? color(o.paperHex) : nil)
        else { return nil }

        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, cg, nil)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return ExportResult(data: out as Data, filename: "\(slug(title)).png", format: .png)
    }

    /// Shared CG renderer used by both PNG export and the on-screen preview.
    static func renderCG(_ result: TraceResult, width W: Int, height H: Int,
                         scale: Double, offX: Double, offY: Double,
                         strokeWeight: Double, ink: CGColor, paper: CGColor?) -> CGImage? {
        let space = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        // Top-left origin to match stroke space.
        ctx.translateBy(x: 0, y: CGFloat(H))
        ctx.scaleBy(x: 1, y: -1)

        if let paper = paper {
            ctx.setFillColor(paper)
            ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
        }
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(CGFloat(strokeWeight))
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        for s in result.strokes where s.points.count >= 2 {
            ctx.beginPath()
            let p0 = s.points[0]
            ctx.move(to: CGPoint(x: p0.x * scale + offX, y: p0.y * scale + offY))
            for p in s.points.dropFirst() {
                ctx.addLine(to: CGPoint(x: p.x * scale + offX, y: p.y * scale + offY))
            }
            if s.closed { ctx.closePath() }
            ctx.strokePath()
        }
        return ctx.makeImage()
    }

    // MARK: - Helpers

    private static func fmt(_ v: Double) -> String {
        // Trim trailing zeros for compact, plotter-friendly path strings.
        var s = String(format: "%.2f", v)
        if s.contains(".") {
            while s.hasSuffix("0") { s.removeLast() }
            if s.hasSuffix(".") { s.removeLast() }
        }
        return s
    }

    private static func xmlEscape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }

    static func slug(_ s: String) -> String {
        let base = s.isEmpty ? "trait" : s
        let mapped = base.lowercased().map { c -> Character in
            c.isLetter || c.isNumber ? c : "-"
        }
        var out = String(mapped)
        while out.contains("--") { out = out.replacingOccurrences(of: "--", with: "-") }
        out = out.trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        return out.isEmpty ? "trait" : out
    }

    /// Parse a #RRGGBB hex into a CGColor. Falls back to black.
    static func color(_ hex: String) -> CGColor {
        var h = hex
        if h.hasPrefix("#") { h.removeFirst() }
        guard h.count == 6, let v = UInt32(h, radix: 16) else {
            return CGColor(red: 0, green: 0, blue: 0, alpha: 1)
        }
        let r = Double((v >> 16) & 0xFF) / 255.0
        let g = Double((v >> 8) & 0xFF) / 255.0
        let b = Double(v & 0xFF) / 255.0
        return CGColor(red: r, green: g, blue: b, alpha: 1)
    }
}
