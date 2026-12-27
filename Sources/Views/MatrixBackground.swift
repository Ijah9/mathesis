import SwiftUI

/// Subtle Matrix-style digital rain background.
struct MatrixBackgroundView: View {
    var opacity: Double = 0.18

    private let columns: [MatrixColumn] = MatrixColumn.makeColumns(count: 28)

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(minimumInterval: 0.8)) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                Canvas { canvas, size in
                    let colW = max(14, size.width / CGFloat(columns.count))
                    let fontSize = max(10, colW * 0.75)
                    let rowH = fontSize * 1.2
                    let rows = Int(size.height / rowH) + 2

                    for (idx, col) in columns.enumerated() {
                        let x = CGFloat(idx) * colW + colW * 0.2
                        let offset = Int(t * col.speed) % max(1, rows)
                        for row in 0..<rows {
                            let charIndex = (row + col.seed) % col.chars.count
                            let ch = col.chars[col.chars.index(col.chars.startIndex, offsetBy: charIndex)]
                            let y = CGFloat((row + offset) % rows) * rowH
                            let head = ((row + offset) % rows) == (rows / 2)
                            let fade = head ? 0.95 : max(0.08, 0.35 - Double(row % 7) * 0.03)
                            let color = head ? Color.white.opacity(fade) : Color(hexString: "#00FF66").opacity(fade)
                            let text = Text(String(ch))
                                .font(.system(size: fontSize, weight: head ? .bold : .regular, design: .monospaced))
                            canvas.draw(text.foregroundStyle(color), at: CGPoint(x: x, y: y))
                        }
                    }
                }
            }
        }
        .opacity(opacity)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct MatrixColumn {
    let seed: Int
    let speed: Double
    let chars: [Character]

    static func makeColumns(count: Int) -> [MatrixColumn] {
        let glyphs: [Character] = Array("0123456789+-=×÷<>∑π√{}[]01ABCDEF")
        return (0..<count).map { i in
            // deterministic pseudo-random from index (no RNG state needed)
            let seed = (i * 7 + 3) % glyphs.count
            let speed = 0.3 + Double((i * 13) % 7) * 0.12
            return MatrixColumn(seed: seed, speed: speed, chars: glyphs)
        }
    }
}
