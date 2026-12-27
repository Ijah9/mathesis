import SwiftUI

/// Visual supports for young learners (optional).
struct VisualSupportView: View {
    let problem: MathProblem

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
    }

    private var countingView: some View {
        let n = min(problem.left, 20)
        return VStack(spacing: 4) {
            Text("Count the objects")
                .font(.system(size: 10))
                .foregroundStyle(Theme.faint)
            wrapDots(count: n, color: Theme.accent)
        }
    }

    private var additionView: some View {
        VStack(spacing: 4) {
            HStack(spacing: 12) {
                wrapDots(count: min(problem.left, 12), color: Theme.mint)
                Text("+").font(.headline).foregroundStyle(Theme.dim)
                wrapDots(count: min(problem.right, 12), color: Theme.accent)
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
                        .fill(i < (left - take) ? Theme.accent : Theme.rose.opacity(0.25))
                        .frame(width: 12, height: 12)
                        .overlay {
                            if i >= (left - take) {
                                Image(systemName: "xmark")
                                    .font(.system(size: 7, weight: .bold))
                                    .foregroundStyle(Theme.rose)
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
                        .fill(i < filled ? Theme.accent : Theme.card)
                        .frame(width: 26, height: 20)
                        .overlay(
                            RoundedRectangle(cornerRadius: 3).stroke(Theme.stroke, lineWidth: 1)
                        )
                }
            }
        }
    }

    private func wrapDots(count: Int, color: Color) -> some View {
        let cols = Array(repeating: GridItem(.fixed(14), spacing: 4), count: min(count, 5))
        return LazyVGrid(columns: cols, spacing: 4) {
            ForEach(0..<max(0, count), id: \.self) { _ in
                Circle().fill(color).frame(width: 12, height: 12)
            }
        }
        .frame(maxWidth: CGFloat(min(count, 5)) * 18)
    }
}

