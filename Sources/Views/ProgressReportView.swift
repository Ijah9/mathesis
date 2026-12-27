import SwiftUI

struct ProgressReportView: View {
    @ObservedObject var controller: MathGameController
    @Environment(\.dismiss) private var dismiss
    @State private var showResetConfirm = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Progress")
                    .font(.display(20, weight: .bold))
                    .foregroundStyle(Theme.text)
                Spacer()
                ShareLink(item: controller.exportProgressText()) {
                    Label("Share progress", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.bordered)
                .help("Share/export a text report. Nothing is shared until you choose a destination.")

                if !controller.missedProblems.isEmpty {
                    Button("Review missed (\(controller.missedProblems.count))") {
                        dismiss()
                        controller.showMissedReview = true
                    }
                    .buttonStyle(.bordered)
                }
                Button("Reset progress") { showResetConfirm = true }
                    .buttonStyle(.bordered)
                    .tint(Theme.rose)
                Button("Done") { dismiss() }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
            }

            HStack(spacing: 16) {
                statCard("Answered", "\(controller.session.answered)")
                statCard("Correct", "\(controller.session.correct)")
                statCard("Accuracy", accuracyText)
                statCard("Missed", "\(controller.missedProblems.count)")
                if controller.streaksEnabled {
                    statCard("Streak", "\(controller.dailyStreak)d")
                }
            }

            Divider().overlay(Theme.stroke)

            let recs = controller.reviewRecommendations()
            VStack(alignment: .leading, spacing: 6) {
                Text("SKILLS DUE FOR REVIEW").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.faint).tracking(1)
                if recs.isEmpty {
                    Text("No skills due for review right now.").font(.system(size: 12)).foregroundStyle(Theme.dim)
                } else {
                    Text(recs.prefix(8).joined(separator: " • ")).font(.system(size: 12)).foregroundStyle(Theme.amber)
                }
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

            Text("SESSION HISTORY").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.faint).tracking(1)
            if controller.sessionHistory.isEmpty {
                Text("No completed sessions yet.").font(.system(size: 12)).foregroundStyle(Theme.dim)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .bottom, spacing: 8) {
                        ForEach(controller.sessionHistory.suffix(20)) { rec in
                            VStack(spacing: 4) {
                                Text("\(Int(rec.accuracy * 100))%")
                                    .font(.system(size: 9))
                                    .foregroundStyle(Theme.faint)
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(rec.accuracy >= 0.8 ? Theme.mint : (rec.accuracy >= 0.6 ? Theme.accent : Theme.rose))
                                    .frame(width: 22, height: max(6, CGFloat(rec.accuracy) * 70))
                                Text(shortDate(rec.date))
                                    .font(.system(size: 8))
                                    .foregroundStyle(Theme.faint)
                                    .frame(width: 28)
                            }
                            .accessibilityLabel("\(shortDate(rec.date)) \(Int(rec.accuracy * 100)) percent, \(rec.correct) of \(rec.answered)")
                        }
                    }
                    .padding(.vertical, 4)
                }
                .frame(height: 110)
            }

            Divider().overlay(Theme.stroke)

            HStack {
                Text("PER-SKILL ACCURACY").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.faint).tracking(1)
                Spacer()
                Text("Lock focuses adaptive practice. Reset clears a skill's history.")
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.faint)
            }
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(controller.skillReports) { report in
                        HStack(spacing: 8) {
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
                            Button(controller.isSkillLocked(report.id) ? "Locked" : "Lock") {
                                controller.toggleSkillLock(report.id)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .tint(controller.isSkillLocked(report.id) ? Theme.amber : Theme.accent)
                            .accessibilityLabel("\(controller.isSkillLocked(report.id) ? "Unlock" : "Lock") \(report.name)")

                            Button("Reset") {
                                controller.resetSkill(report.id)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .accessibilityLabel("Reset \(report.name) progress")
                        }
                    }
                }
            }
        }
        .padding(20)
        .frame(minWidth: 700, minHeight: 620)
        .background(Theme.bg)
        .foregroundStyle(Theme.text)
        .toolbar {
            ToolbarItem {
                ShareLink(item: controller.exportProgressText()) {
                    Label("Share progress", systemImage: "square.and.arrow.up")
                }
                .help("Shares a text progress report. No data is sent unless you choose a destination.")
            }
        }
        .alert("Reset all progress?", isPresented: $showResetConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Reset", role: .destructive) {
                controller.resetAllProgress()
            }
        } message: {
            Text("This clears saved session history, skill accuracy, and the active session on this device.")
        }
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

    private func shortDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "M/d"
        return f.string(from: date)
    }
}
