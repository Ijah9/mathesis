import Foundation

// Phase 5 — Procedural problem generation.
// Each template bounds the operands and produces a correct answer.
// Supports changeable difficulty and math topics.

struct MathProblem: Codable, Equatable {
    let skill: MathSkill
    let prompt: String
    let answer: Int
    let left: Int
    let right: Int
    let choices: [Int]
    let explanation: String

    var operatorSymbol: String {
        switch skill.id {
        case "addition": return "+"
        case "subtraction": return "−"
        case "multiplication": return "×"
        case "division": return "÷"
        default: return "?"
        }
    }

    var text: String { prompt }
}

enum ProblemGenerator {
    static func template(for skill: MathSkill) -> Bool {
        generatableSkillIds.contains(skill.id)
    }

    static var generatableSkillIds: Set<String> {
        ["counting", "addition", "subtraction", "multiplication", "division", "fractions", "decimals", "geometry", "algebra", "precalculus"]
    }

    static var generatableSkills: [MathSkill] {
        MathSkillCatalog.all.filter { generatableSkillIds.contains($0.id) }
    }

    static func generate(skill: MathSkill, difficulty: Difficulty = .normal, band: AgeBand = .upper) -> MathProblem? {
        // Difficulty rises with age band: base difficulty + band bonus.
        let m = difficulty.multiplier + Difficulty.bandBonus(for: band)
        switch skill.id {
        case "counting":
            let start = Int.random(in: 1...(5 * m))
            let answer = start + 1
            let prompt = "What comes after \(start)?"
            let explanation = "When counting, \(start) is followed by \(answer)."
            return MathProblem(skill: skill, prompt: prompt, answer: answer, left: start, right: 1,
                               choices: makeChoices(answer: answer, distractors: [start, start + 2, max(0, start - 1)]),
                               explanation: explanation)

        case "addition":
            let max = 5 * m
            let left = Int.random(in: 1...max)
            let right = Int.random(in: 1...max)
            let answer = left + right
            let prompt = "\(left) + \(right) = ?"
            let explanation = "\(left) + \(right) = \(answer). You combine \(left) and \(right)."
            return MathProblem(skill: skill, prompt: prompt, answer: answer, left: left, right: right,
                               choices: makeChoices(answer: answer, distractors: [answer - 1, answer + 1, left + right + 2, abs(left - right)]),
                               explanation: explanation)

        case "subtraction":
            let max = 5 * m
            let left = Int.random(in: 2...max)
            let right = Int.random(in: 1...(left - 1))
            let answer = left - right
            let prompt = "\(left) − \(right) = ?"
            let explanation = "\(left) − \(right) = \(answer). Start at \(left) and take away \(right)."
            return MathProblem(skill: skill, prompt: prompt, answer: answer, left: left, right: right,
                               choices: makeChoices(answer: answer, distractors: [answer + 1, answer - 1, left + right, abs(right - left) + 1]),
                               explanation: explanation)

        case "multiplication":
            let max = 3 * m + 2
            let left = Int.random(in: 1...max)
            let right = Int.random(in: 1...max)
            let answer = left * right
            let prompt = "\(left) × \(right) = ?"
            let explanation = "\(left) × \(right) = \(answer). That's \(left) groups of \(right)."
            return MathProblem(skill: skill, prompt: prompt, answer: answer, left: left, right: right,
                               choices: makeChoices(answer: answer, distractors: [answer + left, answer - right, left + right, answer + 1]),
                               explanation: explanation)

        case "division":
            let maxFactor = 2 * m + 1
            let right = Int.random(in: 1...max(2, maxFactor))
            let factor = Int.random(in: 1...max(2, maxFactor))
            let left = right * factor
            let answer = factor
            let prompt = "\(left) ÷ \(right) = ?"
            let explanation = "\(left) ÷ \(right) = \(answer) because \(right) × \(answer) = \(left)."
            return MathProblem(skill: skill, prompt: prompt, answer: answer, left: left, right: right,
                               choices: makeChoices(answer: answer, distractors: [answer + 1, answer - 1, left - right, right]),
                               explanation: explanation)

        case "fractions":
            let n = Int.random(in: 2...(2 + m))
            let k = Int.random(in: 1...(2 * m))
            let whole = n * k
            let answer = k
            let prompt = "What is 1/\(n) of \(whole)?"
            let explanation = "1/\(n) of \(whole) is \(answer) because \(whole) ÷ \(n) = \(answer)."
            return MathProblem(skill: skill, prompt: prompt, answer: answer, left: whole, right: n,
                               choices: makeChoices(answer: answer, distractors: [answer + 1, answer - 1, whole - n, n]),
                               explanation: explanation)

        case "decimals":
            let whole = Int.random(in: 1...m)
            let tenths = Int.random(in: 1...9)
            let totalTenths = whole * 10 + tenths
            let answer = totalTenths
            let prompt = "How many tenths are in \(whole).\(tenths)?"
            let explanation = "\(whole).\(tenths) = \(whole) whole and \(tenths) tenths = \(whole * 10) + \(tenths) = \(answer) tenths."
            return MathProblem(skill: skill, prompt: prompt, answer: answer, left: whole, right: tenths,
                               choices: makeChoices(answer: answer, distractors: [answer + 1, answer - 1, whole * 10, tenths]),
                               explanation: explanation)

        case "geometry":
            let w = Int.random(in: 1...(3 * m))
            let h = Int.random(in: 1...(3 * m))
            let perimeter = 2 * (w + h)
            let answer = perimeter
            let prompt = "Perimeter of a \(w)×\(h) rectangle?"
            let explanation = "Perimeter = 2 × (\(w) + \(h)) = 2 × \(w + h) = \(answer)."
            return MathProblem(skill: skill, prompt: prompt, answer: answer, left: w, right: h,
                               choices: makeChoices(answer: answer, distractors: [w * h, w + h, answer + 2, answer - 2]),
                               explanation: explanation)

        case "algebra":
            let a = Int.random(in: 1...(5 * m))
            let x = Int.random(in: 1...(5 * m))
            let b = a + x
            let answer = x
            let prompt = "Solve: x + \(a) = \(b). x = ?"
            let explanation = "x + \(a) = \(b), so x = \(b) − \(a) = \(answer)."
            return MathProblem(skill: skill, prompt: prompt, answer: answer, left: a, right: b,
                               choices: makeChoices(answer: answer, distractors: [answer + 1, answer - 1, b, a]),
                               explanation: explanation)

        case "precalculus":
            let n = Int.random(in: 1...(2 + m))
            let answer = Int(pow(2.0, Double(n)))
            let prompt = "What is 2^\(n)?"
            let explanation = "2^\(n) means multiplying 2 by itself \(n) time(s): result is \(answer)."
            return MathProblem(skill: skill, prompt: prompt, answer: answer, left: 2, right: n,
                               choices: makeChoices(answer: answer, distractors: [answer * 2, max(1, answer / 2), 2 * n, answer + 2]),
                               explanation: explanation)

        default:
            return nil
        }
    }

    /// Build 4 unique choices including the answer, shuffled deterministically-ish.
    static func makeChoices(answer: Int, distractors: [Int]) -> [Int] {
        var set: [Int] = [answer]
        for d in distractors {
            let v = max(0, d)
            if !set.contains(v) { set.append(v) }
            if set.count == 4 { break }
        }
        // fill if needed
        var delta = 1
        while set.count < 4 && delta < 50 {
            let candidate = answer + delta
            if candidate >= 0 && !set.contains(candidate) { set.append(candidate) }
            if set.count < 4 {
                let c2 = answer - delta
                if c2 >= 0 && !set.contains(c2) { set.append(c2) }
            }
            delta += 1
        }
        // Shuffle so correct answer position is not predictable.
        let salt = Int.random(in: 1...997)
        return set.sorted { a, b in
            let ka = (a &* 31 &+ answer &* 7 &+ salt) % 97
            let kb = (b &* 31 &+ answer &* 7 &+ salt) % 97
            if ka == kb { return a < b }
            return ka < kb
        }
    }
}
