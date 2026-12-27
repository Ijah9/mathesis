import Foundation

// Phase 6 — Feedback model and device-local persistence.
// Every answer gets immediate feedback (correct / incorrect with an
// explanation), and the session is persisted locally (UserDefaults with a
// dedicated suite, so nothing real is touched).

struct GameFeedback {
    let problem: MathProblem?
    let isCorrect: Bool
    let message: String
    let explanation: String

    static func feedback(for problem: MathProblem?, isCorrect: Bool) -> GameFeedback {
        guard let problem = problem else {
            return GameFeedback(
                problem: nil,
                isCorrect: isCorrect,
                message: isCorrect ? "Correct!" : "Not quite",
                explanation: isCorrect ? "No problem to explain." : "No problem was presented."
            )
        }
        if isCorrect {
            return GameFeedback(
                problem: problem,
                isCorrect: true,
                message: "Correct!",
                explanation: problem.explanation.isEmpty ? "Well done." : problem.explanation
            )
        } else {
            return GameFeedback(
                problem: problem,
                isCorrect: false,
                message: "Not quite",
                explanation: "The correct answer is \(problem.answer). \(problem.explanation)"
            )
        }
    }
}

struct MissedProblem: Codable, Equatable, Identifiable {
    var id: String { problem.prompt + "|" + String(problem.answer) + "|" + problem.skill.id }
    let problem: MathProblem
    let userAnswer: Int?
}

struct GameSession: Codable, Equatable {
    var answered: Int = 0
    var correct: Int = 0
    var incorrect: Int = 0
    var missed: [MissedProblem] = []

    mutating func record(_ feedback: GameFeedback, userAnswer: Int? = nil) {
        answered += 1
        if feedback.isCorrect {
            correct += 1
        } else {
            incorrect += 1
            if let problem = feedback.problem {
                let miss = MissedProblem(problem: problem, userAnswer: userAnswer)
                if !missed.contains(miss) {
                    missed.append(miss)
                }
            }
        }
    }

    var accuracy: Double? {
        guard answered > 0 else { return nil }
        return Double(correct) / Double(answered)
    }
}

struct GameSettings: Codable, Equatable {
    var difficulty: Difficulty = .normal
    var selectedBand: AgeBand = .toddler
    var selectedTopicId: String? = nil
    var hasOnboarded: Bool = false
    var readAloudEnabled: Bool = true
    var visualSupportsEnabled: Bool = true
    var lockedSkillIds: [String] = []
    var babyMode: Bool = false
    var soundEnabled: Bool = false
    var hapticsEnabled: Bool = true
    var reducedMotion: Bool = false
    var colorBlindMode: Bool = false
    var iCloudSyncEnabled: Bool = false
    var streaksEnabled: Bool = true
    var telemetryOptIn: Bool = false
}

struct ActiveSessionSnapshot: Codable, Equatable {
    var session: GameSession
    var currentProblem: MathProblem?
    var sessionSecondsRemaining: Int
    var sessionEnded: Bool
}

struct SessionHistoryRecord: Codable, Equatable, Identifiable {
    var id: String
    var date: Date
    var band: AgeBand
    var difficulty: Difficulty
    var answered: Int
    var correct: Int
    var durationSeconds: Int

    var accuracy: Double {
        guard answered > 0 else { return 0 }
        return Double(correct) / Double(answered)
    }
}

enum GameSessionStore {
    /// Production suite. Tests pass an isolated suite name.
    static var suiteName = "com.omnigames.mathesis"
    private static let sessionKey = "session"
    private static let settingsKey = "settings"
    private static let engineKey = "engine"

    static func save(_ session: GameSession, suiteName: String? = nil) {
        guard let defaults = UserDefaults(suiteName: suiteName ?? self.suiteName) else { return }
        let data: Data
        do {
            data = try JSONEncoder().encode(session)
        } catch {
            data = Data()
        }
        defaults.set(data, forKey: sessionKey)
    }

    static func load(suiteName: String? = nil) -> GameSession? {
        guard let defaults = UserDefaults(suiteName: suiteName ?? self.suiteName) else { return nil }
        guard let data = defaults.data(forKey: sessionKey) else { return nil }
        return try? JSONDecoder().decode(GameSession.self, from: data)
    }

    static func removeStoredSession(suiteName: String? = nil) {
        let name = suiteName ?? self.suiteName
        guard let defaults = UserDefaults(suiteName: name) else { return }
        defaults.removePersistentDomain(forName: name)
    }

    static func saveSettings(_ settings: GameSettings, suiteName: String? = nil) {
        guard let defaults = UserDefaults(suiteName: suiteName ?? self.suiteName) else { return }
        guard let data = try? JSONEncoder().encode(settings) else { return }
        defaults.set(data, forKey: settingsKey)
    }

    static func loadSettings(suiteName: String? = nil) -> GameSettings? {
        guard let defaults = UserDefaults(suiteName: suiteName ?? self.suiteName) else { return nil }
        guard let data = defaults.data(forKey: settingsKey) else { return nil }
        return try? JSONDecoder().decode(GameSettings.self, from: data)
    }

    static func saveEngine(_ engine: AdaptiveEngine, suiteName: String? = nil) {
        guard let defaults = UserDefaults(suiteName: suiteName ?? self.suiteName) else { return }
        guard let data = try? JSONEncoder().encode(engine) else { return }
        defaults.set(data, forKey: engineKey)
    }

    static func loadEngine(suiteName: String? = nil) -> AdaptiveEngine? {
        guard let defaults = UserDefaults(suiteName: suiteName ?? self.suiteName) else { return nil }
        guard let data = defaults.data(forKey: engineKey) else { return nil }
        return try? JSONDecoder().decode(AdaptiveEngine.self, from: data)
    }

    private static let activeSessionKey = "activeSession"
    private static let historyKey = "sessionHistory"

    static func saveActiveSession(_ snapshot: ActiveSessionSnapshot, suiteName: String? = nil) {
        guard let defaults = UserDefaults(suiteName: suiteName ?? self.suiteName) else { return }
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: activeSessionKey)
    }

    static func loadActiveSession(suiteName: String? = nil) -> ActiveSessionSnapshot? {
        guard let defaults = UserDefaults(suiteName: suiteName ?? self.suiteName) else { return nil }
        guard let data = defaults.data(forKey: activeSessionKey) else { return nil }
        return try? JSONDecoder().decode(ActiveSessionSnapshot.self, from: data)
    }

    static func saveHistory(_ records: [SessionHistoryRecord], suiteName: String? = nil) {
        guard let defaults = UserDefaults(suiteName: suiteName ?? self.suiteName) else { return }
        guard let data = try? JSONEncoder().encode(records) else { return }
        defaults.set(data, forKey: historyKey)
    }

    static func loadHistory(suiteName: String? = nil) -> [SessionHistoryRecord] {
        guard let defaults = UserDefaults(suiteName: suiteName ?? self.suiteName) else { return [] }
        guard let data = defaults.data(forKey: historyKey) else { return [] }
        return (try? JSONDecoder().decode([SessionHistoryRecord].self, from: data)) ?? []
    }

    static func appendHistory(_ record: SessionHistoryRecord, suiteName: String? = nil) {
        var records = loadHistory(suiteName: suiteName)
        records.append(record)
        if records.count > 100 { records = Array(records.suffix(100)) }
        saveHistory(records, suiteName: suiteName)
    }

    static func resetProgress(suiteName: String? = nil) {
        let name = suiteName ?? self.suiteName
        guard let defaults = UserDefaults(suiteName: name) else { return }
        defaults.removeObject(forKey: sessionKey)
        defaults.removeObject(forKey: engineKey)
        defaults.removeObject(forKey: activeSessionKey)
        defaults.removeObject(forKey: historyKey)
        defaults.removeObject(forKey: "dailyStreak")
        defaults.removeObject(forKey: "lastPracticeDay")
        defaults.removeObject(forKey: "bandTransitions")
    }
}
