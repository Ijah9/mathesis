import SwiftUI

/// Visual supports for young learners (optional).
struct VisualSupportView: View {
    let problem: MathProblem
    var babyMode: Bool = false
    var colorBlindMode: Bool = false

    private var dotSize: CGFloat { babyMode ? 18 : 12 }
    private var shapeColor: Color { colorBlindMode ? Theme.sky : Theme.accent }
    private var altColor: Color { colorBlindMode ? Theme.amber : Theme.mint }
    private var removeColor: Color { colorBlindMode ? Theme.orange : Theme.rose }

    var body: some View {
        Group {
            switch problem.skill.id {
            case "counting":
                countingView
            case "addition":
                additionView
            case "subtraction":
                subtractionView
            case "fractions":
                fractionView
            default:
                EmptyView()
            }
        }
        .padding(babyMode ? 12 : 0)
        .background(babyMode ? Theme.card : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityLabel("Visual support for \(problem.prompt)")
    }

    private var countingView: some View {
        let n = min(problem.left, 20)
        return VStack(spacing: 4) {
            Text("Count the objects")
                .font(.system(size: babyMode ? 14 : 10, weight: .medium))
                .foregroundStyle(Theme.dim)
            wrapDots(count: n, color: shapeColor)
        }
    }

    private var additionView: some View {
        VStack(spacing: 4) {
            HStack(spacing: 12) {
                wrapDots(count: min(problem.left, 12), color: altColor)
                Text("+").font(.headline).foregroundStyle(Theme.dim)
                wrapDots(count: min(problem.right, 12), color: shapeColor)
            }
        }
    }

    private var subtractionView: some View {
        let left = min(problem.left, 15)
        let take = min(problem.right, left)
        return VStack(spacing: 4) {
            HStack(spacing: 4) {
                ForEach(0..<left, id: \.self) { i in
                    Circle()
                        .fill(i < (left - take) ? shapeColor : removeColor.opacity(0.25))
                        .frame(width: dotSize, height: dotSize)
                        .overlay {
                            if i >= (left - take) {
                                Image(systemName: "xmark")
                                    .font(.system(size: max(7, dotSize * 0.55), weight: .bold))
                                    .foregroundStyle(removeColor)
                            }
                        }
                }
            }
        }
    }

    private var fractionView: some View {
        let parts = max(1, min(problem.right, 10))
        let filled = 1
        return VStack(spacing: 4) {
            Text("1 of \(parts) equal parts")
                .font(.system(size: 10))
                .foregroundStyle(Theme.faint)
            HStack(spacing: 2) {
                ForEach(0..<parts, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 3)
                        .fill(i < filled ? shapeColor : Theme.card)
                        .frame(width: babyMode ? 34 : 26, height: babyMode ? 26 : 20)
                        .overlay(
                            RoundedRectangle(cornerRadius: 3).stroke(Theme.stroke, lineWidth: 1)
                        )
                }
            }
        }
    }

    private func wrapDots(count: Int, color: Color) -> some View {
        let cols = Array(repeating: GridItem(.fixed(dotSize + 2), spacing: 4), count: min(count, 5))
        return LazyVGrid(columns: cols, spacing: 4) {
            ForEach(0..<max(0, count), id: \.self) { _ in
                Circle().fill(color).frame(width: dotSize, height: dotSize)
            }
        }
        .frame(maxWidth: CGFloat(min(count, 5)) * (dotSize + 6))
    }
}

