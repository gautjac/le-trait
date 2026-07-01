import Foundation
import Vision
import CoreImage
import CoreImage.CIFilterBuiltins
import CoreGraphics
import UIKit

/// The parameters that drive a trace. Every one is live — nudge it and the art
/// re-traces. Deliberately `Codable` so a project can persist its exact recipe.
struct TraceParams: Codable, Equatable, Sendable {
    /// Vision contour detail, 0…1. Higher finds finer ridges (and more noise).
    var detail: Double = 0.55
    /// Binarization midpoint fed to Vision, 0…1. The threshold between ink & paper.
    var threshold: Double = 0.5
    /// Pre-process contrast multiplier, 0.5…3. Crushes midtones toward pure lines.
    var contrast: Double = 1.6
    /// Gaussian blur radius in pixels applied before tracing, 0…8. Tames noise.
    var blur: Double = 1.0
    /// Emphasize edges before Vision sees them (Sobel-style). 0 = off, 1 = full.
    var edgeEmphasis: Double = 0.0
    /// Invert light/dark before tracing.
    var invert: Bool = false

    /// Drop contours whose pixel length is below this (kills speckle). In px.
    var minContourLength: Double = 22
    /// Douglas–Peucker epsilon in pixels. Larger = smoother, fewer nodes.
    var simplify: Double = 1.1
    /// Chaikin smoothing rounds applied after simplification.
    var smooth: Int = 1

    /// Order & join every contour into as few pen-down strokes as possible.
    var continuousLine: Bool = true
    /// Stroke weight in output points.
    var strokeWeight: Double = 1.4

    /// Paper (background) colour, hex.
    var paperHex: String = "#F4EFE4"
    /// Ink (line) colour, hex.
    var inkHex: String = "#141210"

    static let `default` = TraceParams()
}

/// The result of a trace — strokes plus the pixel dimensions they live in, and
/// a couple of stats for the HUD.
struct TraceResult: Sendable {
    var strokes: [Stroke]
    var width: Int
    var height: Int
    var contourCount: Int
    var totalLength: Double

    static let empty = TraceResult(strokes: [], width: 1, height: 1, contourCount: 0, totalLength: 0)
}

/// Turns a photo into line art with Vision's `VNDetectContoursRequest`.
///
/// Pipeline, all on-device:
///   1. Downscale + grayscale + (contrast / blur / edge-emphasis / invert) via Core Image.
///   2. `VNDetectContoursRequest` at the chosen detail & threshold → normalized contours.
///   3. Flatten Vision's nested contour tree into pixel-space polylines.
///   4. Drop short noise, simplify (Douglas–Peucker), smooth (Chaikin).
///   5. Optionally stitch every contour into one continuous nearest-neighbour path.
enum ContourTracer {

    /// Long-side cap for the processing buffer — keeps the trace interactive.
    static let maxDimension = 1000

    enum TraceError: Error { case noImage, visionFailed }

    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    static func trace(_ image: UIImage, params: TraceParams) throws -> TraceResult {
        guard let cg = normalizedCG(image) else { throw TraceError.noImage }
        return try trace(cg: cg, params: params)
    }

    static func trace(cg source: CGImage, params: TraceParams) throws -> TraceResult {
        // --- Downscale to processing size. ---
        let srcW = source.width, srcH = source.height
        guard srcW > 0, srcH > 0 else { throw TraceError.noImage }
        let scale = min(1.0, Double(maxDimension) / Double(max(srcW, srcH)))
        let pw = max(1, Int((Double(srcW) * scale).rounded()))
        let ph = max(1, Int((Double(srcH) * scale).rounded()))

        // --- Core Image pre-processing. ---
        var ci = CIImage(cgImage: source)
        let downscale = CGAffineTransform(scaleX: CGFloat(Double(pw) / Double(srcW)),
                                          y: CGFloat(Double(ph) / Double(srcH)))
        ci = ci.transformed(by: downscale)
        let extent = CGRect(x: 0, y: 0, width: pw, height: ph)

        // Grayscale (kill saturation).
        let mono = CIFilter.colorControls()
        mono.inputImage = ci
        mono.saturation = 0
        mono.contrast = Float(params.contrast)
        mono.brightness = 0
        ci = mono.outputImage ?? ci

        // Optional blur to suppress speckle before contouring.
        if params.blur > 0.01 {
            let blur = CIFilter.gaussianBlur()
            blur.inputImage = ci.clampedToExtent()
            blur.radius = Float(params.blur)
            if let out = blur.outputImage { ci = out.cropped(to: extent) }
        }

        // Optional edge emphasis (blend Sobel edges over the tone).
        if params.edgeEmphasis > 0.01 {
            let edges = CIFilter.edges()
            edges.inputImage = ci
            edges.intensity = Float(2.0 + params.edgeEmphasis * 8.0)
            if let e = edges.outputImage {
                // Edges filter yields bright lines on black; invert so we get
                // dark lines on white, matching contour expectations, then blend.
                let inv = CIFilter.colorInvert()
                inv.inputImage = e
                if let darkEdges = inv.outputImage {
                    let blend = CIFilter.sourceOverCompositing()
                    // Fade the edge layer in by opacity.
                    let fade = CIFilter.colorMatrix()
                    fade.inputImage = darkEdges
                    let a = CGFloat(params.edgeEmphasis)
                    fade.aVector = CIVector(x: 0, y: 0, z: 0, w: a)
                    blend.inputImage = fade.outputImage
                    blend.backgroundImage = ci
                    ci = blend.outputImage ?? ci
                }
            }
        }

        if params.invert {
            let inv = CIFilter.colorInvert()
            inv.inputImage = ci
            ci = inv.outputImage ?? ci
        }

        guard let processed = ciContext.createCGImage(ci, from: extent) else {
            throw TraceError.noImage
        }

        // --- Vision contour detection. ---
        let request = VNDetectContoursRequest()
        request.contrastAdjustment = Float(1.0 + params.detail * 2.0)   // 1…3
        request.detectsDarkOnLight = !params.invert
        request.maximumImageDimension = maxDimension
        if #available(iOS 15.0, *) {
            // contrastPivot is the threshold Vision splits ink/paper around.
            request.contrastPivot = NSNumber(value: Float(params.threshold))
        }

        let handler = VNImageRequestHandler(cgImage: processed, orientation: .up, options: [:])
        do {
            try handler.perform([request])
        } catch {
            throw TraceError.visionFailed
        }
        guard let observation = request.results?.first else {
            return TraceResult(strokes: [], width: pw, height: ph, contourCount: 0, totalLength: 0)
        }

        // --- Flatten the contour tree into pixel polylines. ---
        // Vision returns points in a normalized, bottom-left origin space. We map
        // to top-left pixel space so downstream (SVG, render) is consistent.
        var raw: [[Pt]] = []
        collect(observation.topLevelContours, into: &raw, pw: pw, ph: ph)

        // --- Clean each contour. ---
        var strokes: [Stroke] = []
        for pts in raw {
            guard pts.count >= 2 else { continue }
            let len = Geometry.polylineLength(pts)
            if len < params.minContourLength { continue }
            var cleaned = pts
            if params.simplify > 0 { cleaned = Geometry.simplify(cleaned, epsilon: params.simplify) }
            // Vision contours are closed loops; treat as closed.
            if params.smooth > 0 { cleaned = Geometry.chaikin(cleaned, closed: true, iterations: params.smooth) }
            if cleaned.count >= 3 { strokes.append(Stroke(points: cleaned, closed: true)) }
        }

        // --- Optionally stitch into one continuous line. ---
        if params.continuousLine, strokes.count > 1 {
            strokes = StrokeOrderer.stitch(strokes)
        }

        let total = strokes.reduce(0.0) { $0 + $1.length }
        return TraceResult(strokes: strokes, width: pw, height: ph,
                           contourCount: strokes.count, totalLength: total)
    }

    // MARK: - Contour flattening

    /// Recursively walk Vision's contour hierarchy, appending every contour's
    /// points (converted to top-left pixel space) to `out`.
    private static func collect(_ contours: [VNContour], into out: inout [[Pt]], pw: Int, ph: Int) {
        for contour in contours {
            let path = contour.normalizedPoints  // [simd_float2], bottom-left, 0…1
            if path.count >= 2 {
                var poly: [Pt] = []
                poly.reserveCapacity(path.count)
                for p in path {
                    let x = Double(p.x) * Double(pw)
                    // Flip Y: Vision is bottom-left origin.
                    let y = (1.0 - Double(p.y)) * Double(ph)
                    poly.append(Pt(x, y))
                }
                out.append(poly)
            }
            // Descend into child contours (holes / nested shapes).
            if contour.childContourCount > 0 {
                let children = contour.childContours
                collect(children, into: &out, pw: pw, ph: ph)
            }
        }
    }

    // MARK: - Image normalization

    /// Redraw the image upright as a CGImage (strips EXIF orientation).
    static func normalizedCG(_ image: UIImage) -> CGImage? {
        if image.imageOrientation == .up, let cg = image.cgImage { return cg }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        let upright = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
        return upright.cgImage
    }
}
