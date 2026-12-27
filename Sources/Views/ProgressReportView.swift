import SwiftUI

struct ProgressReportView: View {
    @ObservedObject var controller: MathGameController
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Progress")
                    .font(.display(20, weight: .bold))
                    .foregroundStyle(Theme.text)
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
            }

            HStack(spacing: 16) {
                statCard("Answered", "\(controller.session.answered)")
                statCard("Correct", "\(controller.session.correct)")
                statCard("Accuracy", accuracyText)
            }

            Divider().overlay(Theme.stroke)

            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("STRENGTHS").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.faint).tracking(1)
                    if controller.strengths.isEmpty {
                        Text("Keep practicing to build strengths.").font(.system(size: 12)).foregroundStyle(Theme.dim)
                    } else {
                        ForEach(controller.strengths, id: \.self) { name in
                            Label(name, systemImage: "checkmark.circle.fill").font(.system(size: 12)).foregroundStyle(Theme.mint)
                        }
                    }
                }
                Spacer()
                VStack(alignment: .leading, spacing: 6) {
                    Text("NEEDS PRACTICE").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.faint).tracking(1)
                    if controller.needsPractice.isEmpty {
                        Text("No trouble spots yet.").font(.system(size: 12)).foregroundStyle(Theme.dim)
                    } else {
                        ForEach(controller.needsPractice, id: \.self) { name in
                            Label(name, systemImage: "arrow.triangle.2.circlepath").font(.system(size: 12)).foregroundStyle(Theme.amber)
                        }
                    }
                }
                Spacer()
            }

            Divider().overlay(Theme.stroke)

            Text("PER-SKILL ACCURACY").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.faint).tracking(1)
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(controller.skillReports) { report in
                        HStack {
                            Text(report.name)
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.text)
                                .frame(width: 120, alignment: .leading)
                            SwiftUI.ProgressView(value: report.accuracy ?? 0)
                                .tint((report.accuracy ?? 0) >= 0.85 ? Theme.mint : ((report.accuracy ?? 0) < 0.65 ? Theme.rose : Theme.accent))
                            Text(report.accuracy.map { "\(Int($0 * 100))%" } ?? "—")
                                .font(.monoSmall(11))
                                .foregroundStyle(Theme.dim)
                                .frame(width: 44, alignment: .trailing)
                            Text("(\(report.attempts))")
                                .font(.monoSmall(10))
                                .foregroundStyle(Theme.faint)
                                .frame(width: 32, alignment: .trailing)
                        }
                    }
                }
            }
        }
        .padding(20)
        .frame(minWidth: 560, minHeight: 460)
        .background(Theme.bg)
        .foregroundStyle(Theme.text)
    }

    private var accuracyText: String {
        guard let acc = controller.session.accuracy else { return "—" }
        return "\(Int(acc * 100))%"
    }

    private func statCard(_ label: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.display(20, weight: .bold)).foregroundStyle(Theme.text)
            Text(label).font(.system(size: 10)).foregroundStyle(Theme.faint)
        }
        .frame(maxWidth: .infinity)
        .padding(10)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
