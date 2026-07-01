# Le Trait

**Contours as craft.** A native iOS app that turns a photo into a clean
single-continuous-line / contour drawing, then exports it as a **true-dimension
SVG** for a pen plotter, embroidery machine, or tattoo stencil.

The centerpiece is a surprising use of Vision's **`VNDetectContoursRequest`**:
instead of feature detection, the traced contours become vector line art.

## How it works

1. **Pre-process** (Core Image): downscale → grayscale → adjustable
   contrast / Gaussian blur / Sobel edge-emphasis / invert.
2. **Trace** (`VNDetectContoursRequest`): detail (`contrastAdjustment`) and
   threshold (`contrastPivot`) drive the ink/paper split. Vision's nested
   contour tree is flattened to top-left pixel-space polylines.
3. **Clean**: drop short noise (min-contour-length), simplify
   (Ramer–Douglas–Peucker), smooth (Chaikin).
4. **Order**: optionally stitch every contour into **one continuous line** by
   greedy nearest-endpoint chaining (with flipping) — the pen never lifts.
5. **Export**: build the `<path d="…">` string by hand at true physical
   dimensions (mm + 96-dpi user units), stroked (not filled) for plotters, plus
   a high-DPI PNG. Share sheet + Files. Projects persist in SwiftData (source
   photo + exact params).

A **bundled sample still-life** means trace → tune → SVG-export is fully
demoable in the Simulator with no camera.

## Design

French-first, atelier-of-lines identity: ink on warm cartridge paper,
technical-pen crispness, a blueprint hairline grid, one accent of plotter red,
and a plotter-style draw-on animation on every re-trace.

## Build

```
xcodegen generate
xcodebuild -project LeTrait.xcodeproj -scheme LeTrait \
  -destination 'generic/platform=iOS Simulator' build CODE_SIGNING_ALLOWED=NO
xcodebuild -project LeTrait.xcodeproj -scheme LeTrait \
  -destination 'generic/platform=iOS' build CODE_SIGNING_ALLOWED=NO
```

iOS 26+. Bundle `com.jac.LeTrait`, team 9WZ66DZ69J, Automatic signing.
Unit tests cover simplification, stroke stitching, and SVG path generation
(`Tests/TraitEngineTests.swift`).
