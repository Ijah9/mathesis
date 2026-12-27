import SwiftUI

// SwiftUI views for the math game UI, one input mode per age band.
// Colors come from the OmniKit theme facade (Theme.bg, Theme.text, ...).
// Each input view reports the chosen answer through onAnswer/onSelect.

struct ProblemStatementView: View {
    let problem: MathProblem

    var body: some View {
        Text(problem.text)
            .font(.headline)
            .foregroundStyle(Theme.text)
            .padding(8)
    }
}

struct MultipleChoiceView: View {
    let problem: MathProblem
    let options: [Int]
    @Binding var selected: Int?
    var disabled: Bool = false
    var onSelect: (Int) -> Void

    var body: some View {
        VStack(spacing: 8) {
            ForEach(Array(options.enumerated()), id: \.offset) { idx, option in
                Button {
                    guard !disabled else { return }
                    selected = option
                    onSelect(option)
                } label: {
                    HStack {
                        Text("\(idx + 1).")
                            .font(.monoSmall(11))
                            .foregroundStyle(selected == option ? Theme.bg.opacity(0.8) : Theme.faint)
                            .frame(width: 24, alignment: .leading)
                        Text("\(option)")
                            .frame(maxWidth: .infinity)
                        Spacer().frame(width: 24)
                    }
                    .padding()
                    .padding(.vertical, 6)
                    .background(selected == option ? Theme.accent : Theme.card)
                    .foregroundStyle(selected == option ? Theme.bg : Theme.text)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(selected == option ? Theme.accent : Theme.stroke, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .disabled(disabled)
                .accessibilityLabel("Choice \(idx + 1): \(option)")
                .accessibilityHint("Selects answer \(option)")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Answer choices")
    }
}

struct KeypadView: View {
    var disabled: Bool = false
    var onDigit: (Int) -> Void

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 8) {
            ForEach(0..<10) { digit in
                Button(String(digit)) {
                    guard !disabled else { return }
                    onDigit(digit)
                }
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Theme.card)
                .foregroundStyle(Theme.text)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Theme.stroke, lineWidth: 1))
                .buttonStyle(.plain)
                .disabled(disabled)
                .accessibilityLabel("Digit \(digit)")
            }
        }
    }
}

struct FreeFormInputView: View {
    @Binding var answer: String
    var disabled: Bool = false
    var onSubmit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                TextField("Type your answer", text: $answer)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 16, weight: .medium, design: .monospaced))
                    .disabled(disabled)
                    .onSubmit { if !disabled { onSubmit() } }
                    .accessibilityLabel("Answer")
                    .accessibilityHint("Type the answer, then press Enter or Submit")
                Button("Submit") {
                    guard !disabled else { return }
                    onSubmit()
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
                .disabled(disabled)
                .accessibilityLabel("Submit answer")
            }
            Text("Press Enter or click Submit")
                .font(.system(size: 11))
                .foregroundStyle(Theme.faint)
        }
    }
}

struct BandInputHost: View {
    let band: AgeBand
    let problem: MathProblem
    var nonce: Int = 0
    var disabled: Bool = false
    var onAnswer: (Int?) -> Void

    @State private var selected: Int? = nil
    @State private var typed: String = ""
    @State private var digits: [Int] = []

    private var inputMode: InputMode {
        AgeBandCatalog.all.first { $0.id == band }?.inputMode ?? .freeForm
    }

    var body: some View {
        VStack(spacing: 10) {
            if inputMode == .multipleChoice {
                MultipleChoiceView(
                    problem: problem,
                    options: problem.choices,
                    selected: $selected,
                    disabled: disabled,
                    onSelect: { choice in
                        selected = choice
                        onAnswer(choice)
                    }
                )
            } else if inputMode == .numericKeypad {
                VStack(spacing: 8) {
                    Text(digits.isEmpty ? "Tap numbers, then Submit" : digits.map(String.init).joined())
                        .font(.system(size: 20, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Theme.text)
                        .padding(8)
                        .accessibilityLabel(digits.isEmpty ? "No digits entered" : "Entered \(digits.map(String.init).joined())")
                    KeypadView(disabled: disabled, onDigit: { digits.append($0) })
                    HStack {
                        Button("Clear") { digits.removeAll() }
                            .buttonStyle(.bordered)
                            .disabled(disabled)
                        Button("Submit") {
                            guard !disabled else { return }
                            let value = Int(digits.map(String.init).joined())
                            digits.removeAll()
                            onAnswer(value)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.accent)
                        .disabled(disabled || digits.isEmpty)
                        .accessibilityLabel("Submit answer")
                    }
                }
            } else {
                FreeFormInputView(answer: $typed, disabled: disabled, onSubmit: {
                    let value = Int(typed)
                    typed = ""
                    onAnswer(value)
                })
            }
        }
        .disabled(disabled)
        .opacity(disabled ? 0.72 : 1)
        .id("\(nonce)|" + problem.prompt + "|" + String(problem.answer) + "|" + problem.skill.id)
    }
}

struct ContentView: View {
    @ObservedObject var controller: MathGameController
    @ObservedObject private var engine = ThemeEngine.shared
    @State private var showCustomize = false
    @State private var showProgress = false
    @State private var textScale: Double = 1.0

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            MatrixBackgroundView(opacity: engine.current.appearance == .dark ? 0.22 : 0.10)

            if !controller.hasOnboarded {
                PlacementView(controller: controller)
            } else {
                VStack(spacing: 0) {
                    header
                    Divider().overlay(Theme.stroke)

                    ScrollView {
                        VStack(spacing: 16) {
                            topicAndDifficulty

                            Picker("Age band", selection: Binding(
                                get: { controller.selectedBand },
                                set: { controller.setBand($0) }
                            )) {
                                ForEach(AgeBand.allCases, id: \.self) { band in
                                    Text(band.rawValue.capitalized).tag(band)
                                }
                            }
                            .pickerStyle(.segmented)
                            .padding(.horizontal)

                            sessionPacingBar

                            if controller.sessionEnded {
                                sessionEndScreen
                            } else if let problem = controller.currentProblem {
                                ProblemStatementView(problem: problem)
                                    .scaleEffect(textScale)

                                if let why = controller.whyThisProblem {
                                    Text(why)
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundStyle(Theme.faint)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 4)
                                        .background(Theme.card)
                                        .clipShape(Capsule())
                                        .accessibilityLabel("Why this problem: \(why)")
                                }

                                if controller.visualSupportsEnabled && (controller.selectedBand == .toddler || controller.selectedBand == .early || controller.babyMode) {
                                    VisualSupportView(problem: problem, babyMode: controller.babyMode, colorBlindMode: controller.colorBlindMode)
                                        .padding(.vertical, 4)
                                }

                                BandInputHost(
                                    band: controller.selectedBand,
                                    problem: problem,
                                    nonce: controller.problemNonce,
                                    disabled: controller.feedback != nil,
                                    onAnswer: { answer in
                                        guard controller.feedback == nil else { return }
                                        controller.submit(answer: answer)
                                    }
                                )
                                .id(controller.problemNonce)

                                if let fb = controller.feedback {
                                    Text(fb.message)
                                        .font(.system(size: 14 * textScale, weight: .semibold))
                                        .foregroundStyle(fb.isCorrect ? Theme.mint : Theme.rose)
                                        .padding(4)
                                    Text(fb.explanation)
                                        .font(.system(size: 12 * textScale))
                                        .foregroundStyle(Theme.dim)
                                        .padding(.horizontal)
                                        .multilineTextAlignment(.center)
                                    Text(fb.isCorrect ? "Next question loading..." : "Review the answer — next question loading...")
                                        .font(.system(size: 11))
                                        .foregroundStyle(Theme.faint)
                                        .padding(.top, 2)
                                }

                                HStack(spacing: 12) {
                                    Button("Next") {
                                        controller.loadNext()
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(Theme.accent)
                                    .accessibilityLabel("Next problem")
                                    .accessibilityHint("Loads a new problem")

                                    Text("Score \(controller.session.correct)/\(controller.session.answered)")
                                        .font(.monoSmall(11))
                                        .foregroundStyle(Theme.faint)
                                }
                                .padding(.top, 8)

                            }
                        }
                        .padding(.vertical, 20)
                        .padding(.horizontal, 16)
                    }
                }
            }
        }
        .frame(minWidth: 640, minHeight: 580)
        .foregroundStyle(Theme.text)
        .sheet(isPresented: $showCustomize) {
            CustomizeView(controller: controller, textScale: $textScale)
                .omniThemeRoot()
        }
        .sheet(isPresented: $showProgress) {
            ProgressReportView(controller: controller)
                .omniThemeRoot()
        }
        .sheet(isPresented: $controller.showMissedReview) {
            MissedReviewView(controller: controller)
                .omniThemeRoot()
        }
        .background(hiddenShortcuts)
    }

    private var hiddenShortcuts: some View {
        ZStack {
            Button("") { controller.setDifficulty(.easy) }.keyboardShortcut("1", modifiers: .control).hidden()
            Button("") { controller.setDifficulty(.normal) }.keyboardShortcut("2", modifiers: .control).hidden()
            Button("") { controller.setDifficulty(.hard) }.keyboardShortcut("3", modifiers: .control).hidden()
            Button("") { controller.loadNext() }.keyboardShortcut("n", modifiers: .command).hidden()
            if let problem = controller.currentProblem {
                let mode = AgeBandCatalog.all.first(where: { $0.id == controller.selectedBand })?.inputMode ?? .freeForm
                if mode == .multipleChoice {
                    ForEach(Array(problem.choices.prefix(4).enumerated()), id: \.offset) { idx, choice in
                        Button("") { controller.submit(answer: choice) }
                            .keyboardShortcut(KeyEquivalent(Character("\(idx + 1)")), modifiers: [])
                            .hidden()
                    }
                }
            }
        }
        .frame(width: 0, height: 0)
    }

    private var sessionPacingBar: some View {
        let total = max(1, controller.sessionMinutes * 60)
        let remaining = max(0, controller.sessionSecondsRemaining)
        let progress = 1.0 - (Double(remaining) / Double(total))
        return VStack(spacing: 6) {
            if controller.showsTimer {
                HStack {
                    Text("Session")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.faint)
                    Spacer()
                    Text(timeString(remaining) + " left")
                        .font(.monoSmall(10))
                        .foregroundStyle(Theme.faint)
                }
                ProgressView(value: progress)
                    .tint(Theme.accent)
            } else {
                HStack {
                    Text("Take a break whenever you like.")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.faint)
                    Spacer()
                    Text("\(controller.session.answered) answered")
                        .font(.monoSmall(10))
                        .foregroundStyle(Theme.faint)
                }
            }
        }
        .padding(.horizontal)
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in
            controller.tick()
        }
    }

    private var sessionEndScreen: some View {
        VStack(spacing: 14) {
            Text("Great practice!")
                .font(.display(24, weight: .bold))
                .foregroundStyle(Theme.text)
            Text("You answered \(controller.session.correct) of \(controller.session.answered) correctly.")
                .font(.system(size: 14))
                .foregroundStyle(Theme.dim)
            if let acc = controller.session.accuracy {
                Text("\(Int(acc * 100))% accuracy")
                    .font(.monoSmall(12))
                    .foregroundStyle(Theme.mint)
            }
            Text("Take a break, or keep going when you're ready.")
                .font(.system(size: 12))
                .foregroundStyle(Theme.faint)
            if !controller.missedProblems.isEmpty {
                Text("\(controller.missedProblems.count) to review")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.amber)
            }
            HStack(spacing: 12) {
                Button("Keep going") { controller.continueAfterEnd() }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                Button("Review missed") { controller.showMissedReview = true }
                    .buttonStyle(.bordered)
                    .disabled(controller.missedProblems.isEmpty)
                Button("New session") { controller.resetSession() }
                    .buttonStyle(.bordered)
            }
        }
        .padding(24)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Theme.stroke, lineWidth: 1)
        )
        .padding()
    }

    private func timeString(_ seconds: Int) -> String {
        let m = seconds / 60
        let s = seconds % 60
        return String(format: "%d:%02d", m, s)
    }

    private var topicAndDifficulty: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                Text("Topic")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.dim)
                Picker("Topic", selection: Binding(
                    get: { controller.selectedTopicId ?? "adaptive" },
                    set: { controller.setTopic($0 == "adaptive" ? nil : $0) }
                )) {
                    Text("Adaptive").tag("adaptive")
                    ForEach(controller.availableTopics) { skill in
                        Text(skill.name).tag(skill.id)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)

                Spacer()

                Text("Difficulty")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.dim)
                Picker("Difficulty", selection: Binding(
                    get: { controller.difficulty },
                    set: { controller.setDifficulty($0) }
                )) {
                    ForEach(Difficulty.allCases, id: \.self) { d in
                        Text(d.label).tag(d)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(maxWidth: 260)
            }
            .padding(.horizontal)
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            MatrixLogoView(size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text("Mathesis")
                    .font(.display(18, weight: .bold))
                    .foregroundStyle(Theme.text)
                Text("Math for every age")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.dim)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(engine.current.name)
                    .font(.monoSmall(10))
                    .foregroundStyle(Theme.faint)
                Text(engine.current.appearance == .dark ? "Dark mode" : "Light mode")
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.faint)
            }
            Button {
                showProgress = true
            } label: {
                Label("Progress", systemImage: "chart.bar.fill")
            }
            .buttonStyle(.bordered)
            .keyboardShortcut("p", modifiers: .command)

            Button {
                showCustomize = true
            } label: {
                Label("Customize", systemImage: "slider.horizontal.3")
            }
            .buttonStyle(.bordered)
            .tint(Theme.accent)
            .keyboardShortcut(",", modifiers: .command)
        }
        .padding(16)
        .background(Theme.surface)
    }
}

struct PlacementView: View {
    @ObservedObject var controller: MathGameController
    @State private var selectedBand: AgeBand = .early

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            MatrixLogoView(size: 84)
            Text("Mathesis")
                .font(.display(28, weight: .bold))
                .foregroundStyle(Theme.text)
            Text("Math for every age")
                .font(.system(size: 14))
                .foregroundStyle(Theme.dim)

            VStack(alignment: .leading, spacing: 10) {
                Text("How old is the learner?")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.text)
                ForEach(AgeBandCatalog.all, id: \.id) { info in
                    Button {
                        selectedBand = info.id
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(info.label)
                                    .font(.system(size: 13, weight: .semibold))
                                Text(ageRangeText(info))
                                    .font(.system(size: 11))
                                    .foregroundStyle(Theme.dim)
                            }
                            Spacer()
                            if selectedBand == info.id {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(Theme.accent)
                            }
                        }
                        .padding(12)
                        .background(selectedBand == info.id ? Theme.cardHover : Theme.card)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(selectedBand == info.id ? Theme.accent : Theme.stroke, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: 420)

            Button {
                controller.completeOnboarding(band: selectedBand, topicId: nil)
            } label: {
                Text("Start learning")
                    .frame(maxWidth: 260)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.accent)
            .controlSize(.large)

            Text("You can change age band, topic, and difficulty any time.")
                .font(.system(size: 11))
                .foregroundStyle(Theme.faint)
            Spacer()
        }
        .padding(24)
    }

    private func ageRangeText(_ info: AgeBandInfo) -> String {
        if let max = info.maxAge { return "Ages \(info.minAge)–\(max)" }
        return "Ages \(info.minAge)+"
    }
}

struct MissedReviewView: View {
    @ObservedObject var controller: MathGameController
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Review missed")
                    .font(.display(20, weight: .bold))
                    .foregroundStyle(Theme.text)
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
            }

            if controller.missedProblems.isEmpty {
                Text("No missed problems to review. Nice work!")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.dim)
                    .padding(.top, 20)
                Spacer()
            } else {
                Text("Tap “Retry” to practice a missed problem again.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.faint)

                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(controller.missedProblems) { missed in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(missed.problem.prompt)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(Theme.text)
                                Text("Your answer: \(missed.userAnswer.map(String.init) ?? "—")")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Theme.rose)
                                Text("Correct answer: \(missed.problem.answer)")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(Theme.mint)
                                Text(missed.problem.explanation)
                                    .font(.system(size: 12))
                                    .foregroundStyle(Theme.dim)
                                HStack {
                                    Spacer()
                                    Button("Retry") {
                                        controller.retryMissed(missed)
                                        dismiss()
                                    }
                                    .buttonStyle(.bordered)
                                    .tint(Theme.accent)
                                }
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Theme.card)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Theme.stroke, lineWidth: 1))
                        }
                    }
                }
            }
        }
        .padding(20)
        .frame(minWidth: 560, minHeight: 420)
        .background(Theme.bg)
        .foregroundStyle(Theme.text)
    }
}
