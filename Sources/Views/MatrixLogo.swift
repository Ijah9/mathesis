import SwiftUI

/// Matrix-style logo mark for Mathesis (digital rain / green code aesthetic).
struct MatrixLogoView: View {
    var size: CGFloat = 72

    // Static "rain" columns: (x fraction, chars, highlight row)
    private let columns: [(CGFloat, String, Int)] = [
        (0.05, "10110101", 2),
        (0.18, "01001110", 5),
        (0.32, "11010011", 1),
        (0.46, "00111010", 6),
        (0.60, "10100101", 3),
        (0.74, "01101100", 0),
        (0.88, "11011010", 4),
    ]

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.18, style: .continuous)
                .fill(Color.black)
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.18, style: .continuous)
                        .stroke(Color(hexString: "#00FF66").opacity(0.6), lineWidth: 1)
                )

            // matrix rain
            Canvas { context, canvasSize in
                let fontSize = max(7, size * 0.11)
                let rowH = fontSize * 1.15
                for (xf, chars, highlight) in columns {
                    let x = canvasSize.width * xf
                    for (i, ch) in chars.enumerated() {
                        let y = CGFloat(i) * rowH + fontSize
                        guard y < canvasSize.height - 2 else { break }
                        let isHead = (i == highlight)
                        let alpha = isHead ? 1.0 : max(0.15, 0.55 - Double(i) * 0.04)
                        let color = isHead ? Color.white : Color(hexString: "#00FF66").opacity(alpha)
                        let text = Text(String(ch)).font(.system(size: fontSize, weight: isHead ? .bold : .regular, design: .monospaced))
                        context.draw(text.foregroundStyle(color), at: CGPoint(x: x, y: y))
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: size * 0.18, style: .continuous))

            // center mark
            VStack(spacing: 2) {
                Text("M")
                    .font(.system(size: size * 0.36, weight: .black, design: .monospaced))
                    .foregroundStyle(Color(hexString: "#00FF66"))
                    .shadow(color: Color(hexString: "#00FF66").opacity(0.9), radius: 8)
                Text("MATHESIS")
                    .font(.system(size: size * 0.11, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color(hexString: "#B6FFCB"))
                    .tracking(2)
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Mathesis logo")
    }
}
