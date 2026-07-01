import SwiftUI

/// The atelier-of-lines identity: ink on warm cartridge paper, technical-pen
/// crispness, one accent of plotter red-orange. Everything is muted and precise.
enum Theme {
    // Papers & inks
    static let paper       = Color(hex: "#F4EFE4")   // warm cartridge paper
    static let paperDeep   = Color(hex: "#EAE3D4")   // recessed panels
    static let ink         = Color(hex: "#141210")   // near-black technical ink
    static let inkSoft     = Color(hex: "#4A443B")   // secondary text
    static let inkFaint    = Color(hex: "#8A8272")   // captions, rules
    static let plotter     = Color(hex: "#D6552B")   // the single accent — plotter red
    static let blueprint   = Color(hex: "#2E4B57")   // cool technical accent

    static let hairline    = Color(hex: "#C9C0AD")

    // Type — a technical, drafting feel.
    static func mono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
    static func serif(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }
}

extension Color {
    init(hex: String) {
        var h = hex
        if h.hasPrefix("#") { h.removeFirst() }
        let v = UInt64(h, radix: 16) ?? 0
        let r, g, b, a: Double
        if h.count == 8 {
            r = Double((v >> 24) & 0xFF) / 255
            g = Double((v >> 16) & 0xFF) / 255
            b = Double((v >> 8) & 0xFF) / 255
            a = Double(v & 0xFF) / 255
        } else {
            r = Double((v >> 16) & 0xFF) / 255
            g = Double((v >> 8) & 0xFF) / 255
            b = Double(v & 0xFF) / 255
            a = 1
        }
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}

/// A subtle blueprint hairline grid, drawn behind the canvas for the drafting feel.
struct BlueprintGrid: View {
    var spacing: CGFloat = 26
    var body: some View {
        Canvas { ctx, size in
            var path = Path()
            var x: CGFloat = 0
            while x <= size.width { path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height)); x += spacing }
            var y: CGFloat = 0
            while y <= size.height { path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y)); y += spacing }
            ctx.stroke(path, with: .color(Theme.hairline.opacity(0.35)), lineWidth: 0.5)
        }
        .allowsHitTesting(false)
    }
}
