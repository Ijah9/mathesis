import Foundation

// Phase 4 — Adaptive difficulty engine.
// Based on the research: track per-skill rolling accuracy over the last 10
// responses; practice problems come from skills in the 65–85% "zone";
// below 50% the skill is stepped back; above 85% it is scheduled for spaced
// repetition review instead of intensive practice.

struct SkillPerformance: Codable, Equatable {
    var recent: [Bool] = [] // last N outcomes, oldest first
}

struct AdaptiveEngine: Codable, Equatable {
    var performances: [String: SkillPerformance] = [:]
    private var windowSize: Int = 10

    mutating func record(skillId: String, correct: Bool) {
        var p = performances[skillId] ?? SkillPerformance()
        p.recent.append(correct)
        if p.recent.count > windowSize {
            p.recent.removeFirst(p.recent.count - windowSize)
        }
        performances[skillId] = p
    }

    func accuracy(skillId: String) -> Double? {
        guard let p = performances[skillId], !p.recent.isEmpty else { return nil }
        let correct = p.recent.filter { $0 }.count
        return Double(correct) / Double(p.recent.count)
    }

    func attempts(skillId: String) -> Int {
        performances[skillId]?.recent.count ?? 0
    }

    mutating func resetSkill(skillId: String) {
        performances.removeValue(forKey: skillId)
    }

    /// True when the skill's rolling accuracy sits in the 65–85% practice zone.
    func isInPracticeZone(skillId: String) -> Bool {
        guard let a = accuracy(skillId: skillId) else { return false }
        return a >= 0.65 && a < 0.85
    }

    /// True when the skill's rolling accuracy is below 50% (step back).
    func needsStepBack(skillId: String) -> Bool {
        guard let a = accuracy(skillId: skillId) else { return false }
        return a < 0.50
    }

    /// True when the skill's rolling accuracy is at or above 85% (spaced review).
    func isReadyForReview(skillId: String) -> Bool {
        guard let a = accuracy(skillId: skillId) else { return false }
        return a >= 0.85
    }

    /// Next skill to work on: a skill in the 65–85% zone, else a skill that
    /// needs a step back. Returns nil when every skill is ready for review.
    func selectNextSkill() -> String? {
        selectNextSkill(from: MathSkillCatalog.all.map(\.id))
    }

    func selectNextSkill(from pool: [String]) -> String? {
        for skill in pool {
            if isInPracticeZone(skillId: skill) { return skill }
        }
        for skill in pool {
            if needsStepBack(skillId: skill) { return skill }
        }
        return nil
    }

    /// Seed engine from placement so Adaptive starts at the right level.
    /// Lower-band skills are marked review-ready, current-band skills in-zone,
    /// higher-band skills left unseeded.
    mutating func seed(for band: AgeBand, skills: [MathSkill] = MathSkillCatalog.all) {
        for skill in skills {
            guard performances[skill.id] == nil || (performances[skill.id]?.recent.isEmpty ?? true) else { continue }
            let diff = skill.band.index - band.index
            if diff < 0 {
                // lower band: review-ready (90%)
                performances[skill.id] = SkillPerformance(recent: [true,true,true,true,true,true,true,true,true,false])
            } else if diff == 0 {
                // current band: in-zone (70%)
                performances[skill.id] = SkillPerformance(recent: [true,true,true,true,true,true,true,false,false,false])
            }
            // higher band: leave empty
        }
    }

    /// A skill that is ready for spaced review (>= 85% accuracy).
    func selectReviewSkill() -> String? {
        selectReviewSkill(from: MathSkillCatalog.all.map(\.id))
    }

    func selectReviewSkill(from pool: [String]) -> String? {
        for skill in pool {
            if isReadyForReview(skillId: skill) { return skill }
        }
        return nil
    }
}
