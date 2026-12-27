import Combine
import Foundation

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

    private var engine = AdaptiveEngine()
    private var sessionStartedAt: Date = Date()
    private var timerCancellable: AnyCancellable?
    private let storeSuiteName: String

    init(storeSuiteName: String = GameSessionStore.suiteName) {
        self.storeSuiteName = storeSuiteName
        session = GameSession()
        if let saved = GameSessionStore.loadSettings(suiteName: storeSuiteName) {
            difficulty = saved.difficulty
            selectedBand = saved.selectedBand
            selectedTopicId = saved.selectedTopicId
            hasOnboarded = saved.hasOnboarded
            visualSupportsEnabled = saved.visualSupportsEnabled
        } else {
            difficulty = Difficulty.recommended(for: selectedBand)
        }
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
        guard let skill, let problem = ProblemGenerator.generate(skill: skill, difficulty: difficulty, band: selectedBand) else {
            currentProblem = nil
            feedback = nil
            problemNonce += 1
            persistActive()
            return
        }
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
        let bandPool = ProblemGenerator.generatableSkills.filter { selectedBand.allowsSkillBand($0.band) }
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

    func submit(answer: Int?) {
        guard let problem = currentProblem, !sessionEnded, feedback == nil else { return }
        let isCorrect = answer == problem.answer
        engine.record(skillId: problem.skill.id, correct: isCorrect)
        let fb = GameFeedback.feedback(for: problem, isCorrect: isCorrect)
        session.record(fb)
        feedback = fb
        persist()

        // Auto-advance after feedback (all bands/difficulties). Delay keeps feedback visible.
        let answeredCount = session.answered
        let delay: TimeInterval = isCorrect ? 1.2 : 1.8
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self = self else { return }
            guard self.feedback != nil, self.session.answered == answeredCount else { return }
            self.loadNext()
        }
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
        selectedBand = band
        // Raise difficulty to match the age band (user can still override manually).
        difficulty = Difficulty.recommended(for: band)
        engine.seed(for: band)
        resetSessionClock()
        persist()
        loadNext()
    }

    func completeOnboarding(band: AgeBand, topicId: String?) {
        selectedBand = band
        difficulty = Difficulty.recommended(for: band)
        selectedTopicId = topicId
        hasOnboarded = true
        session = GameSession()
        sessionEnded = false
        engine.seed(for: band)
        resetSessionClock()
        persist()
        loadNext()
    }

    func setVisualSupports(_ enabled: Bool) {
        visualSupportsEnabled = enabled
        persist()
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
        session = GameSession()
        feedback = nil
        sessionEnded = false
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

    func endSession() {
        sessionEnded = true
        persist()
    }

    func continueAfterEnd() {
        sessionEnded = false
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

    func tick() {
        guard !sessionEnded else { return }
        let elapsed = Int(Date().timeIntervalSince(sessionStartedAt))
        let total = sessionMinutes * 60
        sessionSecondsRemaining = max(0, total - elapsed)
        // No time-up pressure for pre-readers / young learners.
        if showsTimer && sessionSecondsRemaining == 0 && session.answered > 0 {
            sessionEnded = true
            persistActive()
        }
    }

    func resetSessionClock() {
        sessionStartedAt = Date()
        sessionSecondsRemaining = sessionMinutes * 60
        sessionEnded = false
    }

    private func persist() {
        GameSessionStore.saveSettings(GameSettings(
            difficulty: difficulty,
            selectedBand: selectedBand,
            selectedTopicId: selectedTopicId,
            hasOnboarded: hasOnboarded,
            readAloudEnabled: false,
            visualSupportsEnabled: visualSupportsEnabled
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
