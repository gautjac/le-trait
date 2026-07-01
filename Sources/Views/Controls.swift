import SwiftUI

/// A drafting-style labeled slider: mono label on the left, live value on the
/// right, a thin plotter-tinted track.
struct TraitSlider: View {
    let label: String
    @Binding var value: Double
    var range: ClosedRange<Double>
    var step: Double = 0
    var format: String = "%.2f"

    var body: some View {
        VStack(spacing: 4) {
            HStack {
                Text(label)
                    .font(Theme.mono(12, .medium))
                    .foregroundStyle(Theme.inkSoft)
                Spacer()
                Text(String(format: format, value))
                    .font(Theme.mono(12, .semibold))
                    .foregroundStyle(Theme.ink)
                    .monospacedDigit()
            }
            if step > 0 {
                Slider(value: $value, in: range, step: step)
            } else {
                Slider(value: $value, in: range)
            }
        }
    }
}

/// A titled group of controls with a hairline rule, like a plate on a drafting
/// board.
struct ControlSection<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text(title.uppercased())
                    .font(Theme.mono(11, .bold))
                    .tracking(1.5)
                    .foregroundStyle(Theme.inkFaint)
                Rectangle()
                    .fill(Theme.hairline)
                    .frame(height: 1)
            }
            content
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.paperDeep)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Theme.hairline, lineWidth: 1)
                )
        )
    }
}

/// A small swatch picker for ink/paper hex colours.
struct SwatchRow: View {
    let label: String
    @Binding var hex: String
    let choices: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(Theme.mono(12, .medium))
                .foregroundStyle(Theme.inkSoft)
            HStack(spacing: 8) {
                ForEach(choices, id: \.self) { c in
                    Circle()
                        .fill(Color(hex: c))
                        .frame(width: 26, height: 26)
                        .overlay(
                            Circle().strokeBorder(hex == c ? Theme.plotter : Theme.hairline,
                                                  lineWidth: hex == c ? 2.5 : 1)
                        )
                        .onTapGesture { hex = c }
                }
            }
        }
    }
}

/// Rounded action button in the atelier idiom.
struct TraitButton: View {
    let title: String
    let system: String
    var filled: Bool = false
    var tint: Color = Theme.ink
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: system)
                .font(Theme.mono(13, .semibold))
                .padding(.vertical, 10)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(filled ? tint : Color.clear)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(tint, lineWidth: filled ? 0 : 1.4)
                )
                .foregroundStyle(filled ? Theme.paper : tint)
        }
        .buttonStyle(.plain)
    }
}
