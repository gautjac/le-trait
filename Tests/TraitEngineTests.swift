import XCTest
@testable import LeTrait

final class TraitEngineTests: XCTestCase {

    // MARK: - Geometry: Douglas–Peucker simplification

    func testSimplifyCollapsesCollinearPoints() {
        // A straight run of points should collapse to just its endpoints.
        let pts = (0...10).map { Pt(Double($0), 0) }
        let simplified = Geometry.simplify(pts, epsilon: 0.5)
        XCTAssertEqual(simplified.count, 2)
        XCTAssertEqual(simplified.first, Pt(0, 0))
        XCTAssertEqual(simplified.last, Pt(10, 0))
    }

    func testSimplifyKeepsSignificantVertex() {
        // A clear corner must survive simplification.
        let pts = [Pt(0, 0), Pt(5, 5), Pt(10, 0)]
        let simplified = Geometry.simplify(pts, epsilon: 1.0)
        XCTAssertEqual(simplified.count, 3)
    }

    func testSimplifyNoOpUnderThreshold() {
        // With epsilon 0, nothing is dropped.
        let pts = [Pt(0, 0), Pt(1, 0.1), Pt(2, 0)]
        XCTAssertEqual(Geometry.simplify(pts, epsilon: 0).count, 3)
    }

    // MARK: - Geometry: Chaikin smoothing

    func testChaikinGrowsAndPreservesClosed() {
        let square = [Pt(0, 0), Pt(10, 0), Pt(10, 10), Pt(0, 10)]
        let smoothed = Geometry.chaikin(square, closed: true, iterations: 1)
        // Each edge yields two points for a closed loop.
        XCTAssertEqual(smoothed.count, square.count * 2)
    }

    func testChaikinNoOpZeroIterations() {
        let pts = [Pt(0, 0), Pt(1, 1), Pt(2, 0)]
        XCTAssertEqual(Geometry.chaikin(pts, closed: false, iterations: 0), pts)
    }

    // MARK: - Stroke length

    func testStrokeLengthOpen() {
        let s = Stroke(points: [Pt(0, 0), Pt(3, 4)], closed: false)
        XCTAssertEqual(s.length, 5, accuracy: 1e-9)
    }

    func testStrokeLengthClosedAddsReturnLeg() {
        // Unit square perimeter = 4.
        let s = Stroke(points: [Pt(0, 0), Pt(1, 0), Pt(1, 1), Pt(0, 1)], closed: true)
        XCTAssertEqual(s.length, 4, accuracy: 1e-9)
    }

    // MARK: - StrokeOrderer: continuous-line stitching

    func testStitchProducesSingleStroke() {
        let a = Stroke(points: [Pt(0, 0), Pt(1, 0), Pt(1, 1)], closed: true)
        let b = Stroke(points: [Pt(5, 5), Pt(6, 5), Pt(6, 6)], closed: true)
        let c = Stroke(points: [Pt(2, 0), Pt(3, 0)], closed: false)
        let out = StrokeOrderer.stitch([a, b, c])
        XCTAssertEqual(out.count, 1, "Everything must weld into one continuous stroke")
        XCTAssertFalse(out[0].closed)
        XCTAssertGreaterThan(out[0].points.count, 3)
    }

    func testStitchSingleStrokeIsIdentityOpen() {
        let a = Stroke(points: [Pt(0, 0), Pt(1, 0)], closed: false)
        let out = StrokeOrderer.stitch([a])
        XCTAssertEqual(out.count, 1)
    }

    func testStitchStartsAtTopLeftMost() {
        // The chain should begin at the run whose start minimizes x+y.
        let far = Stroke(points: [Pt(9, 9), Pt(9, 8)], closed: false)
        let near = Stroke(points: [Pt(0, 0), Pt(0, 1)], closed: false)
        let out = StrokeOrderer.stitch([far, near])
        XCTAssertEqual(out.first?.points.first, Pt(0, 0))
    }

    // MARK: - SVG export: path string generation

    func testPathDataMoveAndLine() {
        let s = Stroke(points: [Pt(0, 0), Pt(10, 0), Pt(10, 10)], closed: false)
        let d = TraitExporter.pathData([s], scale: 1, offX: 0, offY: 0)
        XCTAssertTrue(d.hasPrefix("M 0 0"))
        XCTAssertTrue(d.contains("L 10 0"))
        XCTAssertTrue(d.contains("L 10 10"))
        XCTAssertFalse(d.contains("Z"))
    }

    func testPathDataClosedAppendsZ() {
        let s = Stroke(points: [Pt(0, 0), Pt(1, 0), Pt(1, 1)], closed: true)
        let d = TraitExporter.pathData([s], scale: 1, offX: 0, offY: 0)
        XCTAssertTrue(d.contains("Z"))
    }

    func testPathDataAppliesScaleAndOffset() {
        let s = Stroke(points: [Pt(1, 2), Pt(3, 4)], closed: false)
        let d = TraitExporter.pathData([s], scale: 2, offX: 10, offY: 100)
        // (1,2) → (12,104); (3,4) → (16,108)
        XCTAssertTrue(d.contains("M 12 104"))
        XCTAssertTrue(d.contains("L 16 108"))
    }

    func testSVGExportIsWellFormedAndSized() {
        let result = TraceResult(strokes: [Stroke(points: [Pt(0, 0), Pt(50, 0), Pt(50, 50), Pt(0, 50)], closed: true)],
                                 width: 100, height: 100, contourCount: 1, totalLength: 200)
        var opts = TraitExporter.Options()
        opts.format = .svg
        opts.paper = .a4
        guard let out = TraitExporter.exportSVG(result, title: "test essai", options: opts) else {
            return XCTFail("SVG export returned nil")
        }
        let svg = String(data: out.data, encoding: .utf8) ?? ""
        XCTAssertTrue(svg.contains("<svg"))
        XCTAssertTrue(svg.contains("</svg>"))
        XCTAssertTrue(svg.contains("<path"))
        XCTAssertTrue(svg.contains("mm\""), "SVG must carry physical mm dimensions")
        XCTAssertTrue(svg.contains("stroke-width"))
        XCTAssertTrue(svg.contains("fill=\"none\""), "Line art must be stroked, not filled")
        XCTAssertEqual(out.filename, "test-essai.svg")
    }

    func testSlugSanitizes() {
        XCTAssertEqual(TraitExporter.slug("Nature morte, au vase!"), "nature-morte-au-vase")
        XCTAssertEqual(TraitExporter.slug(""), "trait")
        XCTAssertEqual(TraitExporter.slug("   "), "trait")
    }

    func testColorParsing() {
        let c = TraitExporter.color("#D6552B")
        let comps = c.components ?? []
        XCTAssertEqual(comps.count, 4)
        XCTAssertEqual(Double(comps[0]), 0xD6 / 255.0, accuracy: 0.01)
        XCTAssertEqual(Double(comps[1]), 0x55 / 255.0, accuracy: 0.01)
        XCTAssertEqual(Double(comps[2]), 0x2B / 255.0, accuracy: 0.01)
    }

    // MARK: - TraceParams codec

    func testTraceParamsRoundTrip() throws {
        var p = TraceParams.default
        p.detail = 0.7; p.continuousLine = false; p.inkHex = "#2E4B57"; p.smooth = 3
        let data = try JSONEncoder().encode(p)
        let back = try JSONDecoder().decode(TraceParams.self, from: data)
        XCTAssertEqual(back, p)
    }

    // MARK: - Sample image + full trace pipeline (no camera needed)

    func testSampleImageTraces() throws {
        let sample = try XCTUnwrap(SampleImage.make(width: 400, height: 500))
        let cg = try XCTUnwrap(ContourTracer.normalizedCG(sample))
        let result = try ContourTracer.trace(cg: cg, params: .default)
        XCTAssertGreaterThan(result.strokes.count, 0, "The bundled sample must yield strokes")
        XCTAssertEqual(result.width, 400)
        XCTAssertEqual(result.height, 500)
        // And it must export to a non-empty SVG.
        let out = try XCTUnwrap(TraitExporter.exportSVG(result, title: "sample", options: .init()))
        XCTAssertGreaterThan(out.data.count, 100)
    }

    func testContinuousLineCollapsesToOneStroke() throws {
        let sample = try XCTUnwrap(SampleImage.make(width: 300, height: 300))
        let cg = try XCTUnwrap(ContourTracer.normalizedCG(sample))
        var p = TraceParams.default
        p.continuousLine = true
        let result = try ContourTracer.trace(cg: cg, params: p)
        if result.contourCount > 0 {
            XCTAssertEqual(result.strokes.count, 1, "Continuous mode must yield exactly one stroke")
        }
    }
}
