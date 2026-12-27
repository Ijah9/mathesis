import Combine
import Foundation
import AppKit

// Phase 7 — Game loop controller.
// Binds the adaptive engine, problem generation and the session together
// for the UI: loadNext() presents the next problem; submit(answer:)
// records the answer in the engine and session and stores feedback.

final class MathGameController: ObservableObject {
    @Published var currentProblem: MathProblem?
    @Published var feedback: GameFeedback?
    @Published private(set) var session: GameSession
    @Published var difficulty: Difficulty = .normal
    @Published var selectedTopicId: String? = nil // nil = adaptive/auto
    @Published var selectedBand: AgeBand = .toddler
    @Published var hasOnboarded: Bool = false
    @Published var sessionEnded: Bool = false
    @Published private(set) var sessionSecondsRemaining: Int = 0
    @Published var visualSupportsEnabled: Bool = true
    @Published private(set) var problemNonce: Int = 0
    @Published private(set) var lockedSkillIds: Set<String> = []
    @Published private(set) var sessionHistory: [SessionHistoryRecord] = []
    @Published var showMissedReview: Bool = false
    @Published var babyMode: Bool = false
    @Published var soundEnabled: Bool = false
    @Published var hapticsEnabled: Bool = true
    @Published var reducedMotion: Bool = false
    @Published var colorBlindMode: Bool = false
    @Published var iCloudSyncEnabled: Bool = false
    @Published var streaksEnabled: Bool = true
    @Published var telemetryOptIn: Bool = false
    @Published private(set) var dailyStreak: Int = 0
    @Published private(set) var lastPracticeDay: String? = nil

    private var engine = AdaptiveEngine()
    private var sessionStartedAt: Date = Date()
    private var timerCancellable: AnyCancellable?
    private let storeSuiteName: String
    private var lastPrompt: String? = nil
    private var historyRecordedForCurrentSession = false

    init(storeSuiteName: String = GameSessionStore.suiteName) {
        self.storeSuiteName = storeSuiteName
        session = GameSession()
        if let saved = GameSessionStore.loadSettings(suiteName: storeSuiteName) {
            difficulty = saved.difficulty
            selectedBand = saved.selectedBand
            selectedTopicId = saved.selectedTopicId
            hasOnboarded = saved.hasOnboarded
            visualSupportsEnabled = saved.visualSupportsEnabled
            lockedSkillIds = Set(saved.lockedSkillIds)
            babyMode = saved.babyMode
            soundEnabled = saved.soundEnabled
            hapticsEnabled = saved.hapticsEnabled
            reducedMotion = saved.reducedMotion
            colorBlindMode = saved.colorBlindMode
            iCloudSyncEnabled = saved.iCloudSyncEnabled
            streaksEnabled = saved.streaksEnabled
            telemetryOptIn = saved.telemetryOptIn
        } else {
            difficulty = Difficulty.recommended(for: selectedBand)
        }
        sessionHistory = GameSessionStore.loadHistory(suiteName: storeSuiteName)
        loadStreak()
        if let savedEngine = GameSessionStore.loadEngine(suiteName: storeSuiteName) {
            engine = savedEngine
        }
        resetSessionClock()
        if let snap = GameSessionStore.loadActiveSession(suiteName: storeSuiteName) {
            session = snap.session
            sessionEnded = snap.sessionEnded
            let total = sessionMinutes * 60
            let remaining = min(max(0, snap.sessionSecondsRemaining), total)
            sessionSecondsRemaining = remaining
            // Restore clock so tick() preserves saved remaining time.
            sessionStartedAt = Date().addingTimeInterval(-Double(total - remaining))
            if let problem = snap.currentProblem {
                currentProblem = problem
            } else {
                loadNext()
            }
        } else {
            loadNext()
        }
    }

    var availableTopics: [MathSkill] {
        ProblemGenerator.generatableSkills.filter { selectedBand.allowsSkillBand($0.band) }
    }

    var sessionMinutes: Int {
        AgeBandCatalog.all.first(where: { $0.id == selectedBand })?.sessionMinutes ?? 10
    }

    /// Gentle pacing: show timer for older bands; toddlers/early get no time pressure.
    var showsTimer: Bool {
        switch selectedBand {
        case .toddler, .early: return false
        case .upper, .teen, .adult: return true
        }
    }

    var timerIsOptional: Bool { !showsTimer }

    func loadNext() {
        guard !sessionEnded else { return }
        let skill = pickSkill()
        guard let skill else {
            currentProblem = nil
            feedback = nil
            problemNonce += 1
            persistActive()
            return
        }
        // Avoid repeating the same prompt back-to-back.
        var chosen: MathProblem? = nil
        for _ in 0..<6 {
            if let p = ProblemGenerator.generate(skill: skill, difficulty: difficulty, band: selectedBand) {
                if p.prompt != lastPrompt || chosen == nil { chosen = p }
                if p.prompt != lastPrompt { break }
            }
        }
        guard let problem = chosen else {
            currentProblem = nil
            feedback = nil
            problemNonce += 1
            persistActive()
            return
        }
        lastPrompt = problem.prompt
        currentProblem = problem
        feedback = nil
        problemNonce += 1
        persistActive()
    }

    private func pickSkill() -> MathSkill? {
        if let id = selectedTopicId, let chosen = MathSkillCatalog.all.first(where: { $0.id == id }) {
            return chosen
        }
        // Band-aware adaptive selection.
        var bandPool = ProblemGenerator.generatableSkills.filter { selectedBand.allowsSkillBand($0.band) }
        if !lockedSkillIds.isEmpty {
            let locked = bandPool.filter { lockedSkillIds.contains($0.id) }
            if !locked.isEmpty { bandPool = locked }
        }
        let poolIds = Set(bandPool.map(\.id))

        let candidates = [engine.selectNextSkill(from: bandPool.map(\.id)),
                          engine.selectReviewSkill(from: bandPool.map(\.id))].compactMap { $0 }
        if let id = candidates.first(where: { poolIds.contains($0) }),
           let skill = MathSkillCatalog.all.first(where: { $0.id == id }) {
            return skill
        }
        // Fallback: prefer same-band skill, then any allowed.
        if let same = bandPool.first(where: { $0.band == selectedBand }) { return same }
        return bandPool.first ?? ProblemGenerator.generatableSkills.first
    }

    var whyThisProblem: String? {
        guard let p = currentProblem else { return nil }
        let topic = selectedTopicId == nil ? "Adaptive" : "Topic"
        return "\(topic) • \(p.skill.name) • \(p.skill.band.rawValue.capitalized) band • \(difficulty.label)"
    }

    func submit(answer: Int?) {
        guard let problem = currentProblem, !sessionEnded, feedback == nil else { return }
        let isCorrect = answer == problem.answer
        engine.record(skillId: problem.skill.id, correct: isCorrect)
        let fb = GameFeedback.feedback(for: problem, isCorrect: isCorrect)
        session.record(fb, userAnswer: answer)
        if isCorrect {
            session.missed.removeAll { $0.problem.prompt == problem.prompt && $0.problem.answer == problem.answer }
        }
        feedback = fb
        recordPracticeDay()
        adaptDifficultyFromPerformance()
        persist()
        triggerFeedbackSignals(correct: isCorrect)

        // Auto-advance after feedback (all bands/difficulties). Delay keeps feedback visible.
        let answeredCount = session.answered
        let delay: TimeInterval = isCorrect ? 3.5 : 1.8
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self = self else { return }
            guard self.feedback != nil, self.session.answered == answeredCount else { return }
            self.loadNext()
        }
    }

    private func adaptDifficultyFromPerformance() {
        // Progressive complexity within band based on recent session pattern.
        guard session.answered >= 5 else { return }
        let recent = max(0, session.answered - 5)
        let recentCorrect = session.correct - max(0, session.correct - (session.answered - recent)) // approximate
        // Use overall recent window via accuracy when enough answers.
        let acc = session.accuracy ?? 0
        if acc >= 0.85, difficulty == .easy { difficulty = .normal; persist() }
        else if acc >= 0.9, difficulty == .normal, session.answered % 5 == 0 { difficulty = .hard; persist() }
        else if acc <= 0.4, difficulty == .hard { difficulty = .normal; persist() }
        else if acc <= 0.3, difficulty == .normal { difficulty = .easy; persist() }
        _ = recentCorrect
    }

    private func triggerFeedbackSignals(correct: Bool) {
        #if os(macOS)
        if hapticsEnabled {
            NSHapticFeedbackManager.defaultPerformer.perform(correct ? .alignment : .generic, performanceTime: .now)
        }
        if soundEnabled {
            if correct { NSSound(named: NSSound.Name("Glass"))?.play() }
            else { NSSound(named: NSSound.Name("Tink"))?.play() }
        }
        #endif
    }

    var missedProblems: [MissedProblem] { session.missed }

    func removeMissed(_ missed: MissedProblem) {
        session.missed.removeAll { $0.id == missed.id }
        persistActive()
    }

    func retryMissed(_ missed: MissedProblem) {
        // Practice the missed problem again; keep it in list until answered correctly.
        sessionEnded = false
        currentProblem = missed.problem
        feedback = nil
        problemNonce += 1
        lastPrompt = missed.problem.prompt
        persistActive()
    }

    func setDifficulty(_ newDifficulty: Difficulty) {
        difficulty = newDifficulty
        persist()
        loadNext()
    }

    func setTopic(_ skillId: String?) {
        selectedTopicId = skillId
        persist()
        loadNext()
    }

    func setBand(_ band: AgeBand) {
        let from = selectedBand
        selectedBand = band
        // Raise difficulty to match the age band (user can still override manually).
        difficulty = Difficulty.recommended(for: band)
        engine.seed(for: band)
        recordBandTransition(from: from, to: band)
        resetSessionClock()
        persist()
        loadNext()
    }

    private func recordBandTransition(from: AgeBand, to: AgeBand) {
        guard from != to else { return }
        let key = "bandTransitions"
        let d = UserDefaults(suiteName: storeSuiteName)
        var list = (d?.array(forKey: key) as? [String]) ?? []
        list.append("\(from.rawValue)->\(to.rawValue)@\(dayString())")
        if list.count > 200 { list = Array(list.suffix(200)) }
        d?.set(list, forKey: key)
    }

    func bandTransitions() -> [String] {
        let d = UserDefaults(suiteName: storeSuiteName)
        return (d?.array(forKey: "bandTransitions") as? [String]) ?? []
    }

    func completeOnboarding(band: AgeBand, topicId: String?) {
        selectedBand = band
        difficulty = Difficulty.recommended(for: band)
        selectedTopicId = topicId
        hasOnboarded = true
        session = GameSession()
        sessionEnded = false
        historyRecordedForCurrentSession = false
        engine.seed(for: band)
        resetSessionClock()
        persist()
        loadNext()
    }

    func setVisualSupports(_ enabled: Bool) {
        visualSupportsEnabled = enabled
        persist()
    }
    func setBabyMode(_ enabled: Bool) { babyMode = enabled; if enabled { soundEnabled = true; visualSupportsEnabled = true }; persist() }
    func setSoundEnabled(_ enabled: Bool) { soundEnabled = enabled; persist() }
    func setHapticsEnabled(_ enabled: Bool) { hapticsEnabled = enabled; persist() }
    func setReducedMotion(_ enabled: Bool) { reducedMotion = enabled; persist() }
    func setColorBlindMode(_ enabled: Bool) { colorBlindMode = enabled; persist() }
    func setICloudSyncEnabled(_ enabled: Bool) { iCloudSyncEnabled = enabled; persist() } // opt-in only; local-first (no cloud upload in this build)
    func setStreaksEnabled(_ enabled: Bool) { streaksEnabled = enabled; persist() }
    func setTelemetryOptIn(_ enabled: Bool) { telemetryOptIn = enabled; persist() }

    func reviewRecommendations() -> [String] {
        skillReports.filter { ($0.attempts == 0) || (($0.accuracy ?? 1.0) < 0.75) }.map { $0.name }
    }

    func exportProgressText() -> String {
        var lines: [String] = []
        lines.append("Mathesis Progress Report")
        lines.append("Generated: \(Date().formatted())")
        lines.append("Band: \(selectedBand.rawValue)  Difficulty: \(difficulty.label)")
        lines.append("Session: \(session.correct)/\(session.answered) correct")
        lines.append("")
        lines.append("Strengths: \(strengths.isEmpty ? "—" : strengths.joined(separator: ", "))")
        lines.append("Needs practice: \(needsPractice.isEmpty ? "—" : needsPractice.joined(separator: ", "))")
        lines.append("")
        lines.append("Per-skill:")
        for r in skillReports {
            let acc = r.accuracy.map { "\(Int($0 * 100))%" } ?? "—"
            lines.append("- \(r.name): \(acc) (\(r.attempts) attempts)")
        }
        lines.append("")
        lines.append("Recent sessions:")
        for rec in sessionHistory.suffix(10) {
            lines.append("- \(rec.date.formatted(date: .abbreviated, time: .omitted)): \(rec.correct)/\(rec.answered) (\(Int(rec.accuracy*100))%), \(rec.band.rawValue), \(rec.difficulty.label)")
        }
        return lines.joined(separator: "\n")
    }

    private func dayString(_ date: Date = Date()) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f.string(from: date)
    }

    private func loadStreak() {
        let d = UserDefaults(suiteName: storeSuiteName)
        dailyStreak = d?.integer(forKey: "dailyStreak") ?? 0
        lastPracticeDay = d?.string(forKey: "lastPracticeDay")
    }

    private func recordPracticeDay() {
        guard streaksEnabled else { return }
        let today = dayString()
        let d = UserDefaults(suiteName: storeSuiteName)
        if lastPracticeDay == today { return }
        if let last = lastPracticeDay,
           let lastDate = { () -> Date? in let f=DateFormatter(); f.dateFormat="yyyy-MM-dd"; return f.date(from:last) }(),
           let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Calendar.current.startOfDay(for: Date())),
           Calendar.current.isDate(lastDate, inSameDayAs: yesterday) {
            dailyStreak += 1
        } else {
            dailyStreak = 1
        }
        lastPracticeDay = today
        d?.set(dailyStreak, forKey: "dailyStreak")
        d?.set(today, forKey: "lastPracticeDay")
    }

    struct SkillReport: Identifiable {
        let id: String
        let name: String
        let accuracy: Double?
        let attempts: Int
    }

    var skillReports: [SkillReport] {
        MathSkillCatalog.all.map { skill in
            let acc = engine.accuracy(skillId: skill.id)
            let attempts = engine.attempts(skillId: skill.id)
            return SkillReport(id: skill.id, name: skill.name, accuracy: acc, attempts: attempts)
        }
    }

    var strengths: [String] {
        skillReports.filter { ($0.accuracy ?? 0) >= 0.85 && $0.attempts >= 3 }.map(\.name)
    }

    var needsPractice: [String] {
        skillReports.filter { ($0.accuracy ?? 1) < 0.65 && $0.attempts >= 3 }.map(\.name)
    }

    func resetSession() {
        recordSessionHistoryIfNeeded()
        session = GameSession()
        feedback = nil
        sessionEnded = false
        historyRecordedForCurrentSession = false
        resetSessionClock()
        loadNext()
    }

    func endSession() {
        guard !sessionEnded else { return }
        sessionEnded = true
        recordSessionHistoryIfNeeded()
        persist()
    }

    func continueAfterEnd() {
        sessionEnded = false
        resetSessionClock()
        loadNext()
    }

    func tick() {
        guard !sessionEnded else { return }
        let elapsed = Int(Date().timeIntervalSince(sessionStartedAt))
        let total = sessionMinutes * 60
        sessionSecondsRemaining = max(0, total - elapsed)
        // No time-up pressure for pre-readers / young learners.
        if showsTimer && sessionSecondsRemaining == 0 && session.answered > 0 {
            endSession()
        }
    }

    func resetSessionClock() {
        sessionStartedAt = Date()
        sessionSecondsRemaining = sessionMinutes * 60
        sessionEnded = false
    }

    func toggleSkillLock(_ skillId: String) {
        if lockedSkillIds.contains(skillId) { lockedSkillIds.remove(skillId) }
        else { lockedSkillIds.insert(skillId) }
        persist()
    }

    func isSkillLocked(_ skillId: String) -> Bool { lockedSkillIds.contains(skillId) }

    func resetSkill(_ skillId: String) {
        engine.resetSkill(skillId: skillId)
        persist()
    }

    func resetAllProgress() {
        GameSessionStore.resetProgress(suiteName: storeSuiteName)
        engine = AdaptiveEngine()
        session = GameSession()
        sessionHistory = []
        lockedSkillIds = []
        feedback = nil
        sessionEnded = false
        lastPrompt = nil
        historyRecordedForCurrentSession = false
        resetSessionClock()
        persist()
        loadNext()
    }

    private func recordSessionHistoryIfNeeded() {
        guard session.answered > 0, !historyRecordedForCurrentSession else { return }
        let elapsed = max(0, (sessionMinutes * 60) - sessionSecondsRemaining)
        let record = SessionHistoryRecord(
            id: UUID().uuidString,
            date: Date(),
            band: selectedBand,
            difficulty: difficulty,
            answered: session.answered,
            correct: session.correct,
            durationSeconds: elapsed
        )
        GameSessionStore.appendHistory(record, suiteName: storeSuiteName)
        sessionHistory = GameSessionStore.loadHistory(suiteName: storeSuiteName)
        historyRecordedForCurrentSession = true
        logTelemetry(event: "session_end", payload: [
            "band": selectedBand.rawValue,
            "difficulty": difficulty.label,
            "answered": "\(session.answered)",
            "correct": "\(session.correct)",
            "durationSeconds": "\(elapsed)",
            "timerShown": "\(showsTimer)",
            "visualSupports": "\(visualSupportsEnabled)",
            "babyMode": "\(babyMode)"
        ])
    }

    private func telemetryFileURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        let dir = base.appendingPathComponent("Mathesis", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("telemetry.jsonl")
    }

    private func logTelemetry(event: String, payload: [String: String]) {
        guard telemetryOptIn else { return }
        var row = payload
        row["event"] = event
        row["ts"] = ISO8601DateFormatter().string(from: Date())
        row["appVersion"] = "0.2.0"
        // anonymized: no user identity, no free-text answers
        if let data = try? JSONSerialization.data(withJSONObject: row),
           let line = String(data: data, encoding: .utf8) {
            let url = telemetryFileURL()
            if let handle = try? FileHandle(forWritingTo: url) {
                handle.seekToEndOfFile()
                if let d = (line + "\n").data(using: .utf8) { handle.write(d) }
                try? handle.close()
            } else {
                try? (line + "\n").data(using: .utf8)?.write(to: url)
            }
        }
    }

    private func persist() {
        GameSessionStore.saveSettings(GameSettings(
            difficulty: difficulty,
            selectedBand: selectedBand,
            selectedTopicId: selectedTopicId,
            hasOnboarded: hasOnboarded,
            readAloudEnabled: false,
            visualSupportsEnabled: visualSupportsEnabled,
            lockedSkillIds: Array(lockedSkillIds).sorted(),
            babyMode: babyMode,
            soundEnabled: soundEnabled,
            hapticsEnabled: hapticsEnabled,
            reducedMotion: reducedMotion,
            colorBlindMode: colorBlindMode,
            iCloudSyncEnabled: iCloudSyncEnabled,
            streaksEnabled: streaksEnabled,
            telemetryOptIn: telemetryOptIn
        ), suiteName: storeSuiteName)
        GameSessionStore.saveEngine(engine, suiteName: storeSuiteName)
        persistActive()
    }

    private func persistActive() {
        GameSessionStore.saveActiveSession(ActiveSessionSnapshot(
            session: session,
            currentProblem: currentProblem,
            sessionSecondsRemaining: sessionSecondsRemaining,
            sessionEnded: sessionEnded
        ), suiteName: storeSuiteName)
    }
}
