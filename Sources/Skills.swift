import Foundation

// Phase 3 — Skill catalog, mapped to age bands.

struct MathSkill: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let band: AgeBand
}

enum MathSkillCatalog {
    static let all: [MathSkill] = [
        MathSkill(id: "counting", name: "Counting", band: .toddler),
        MathSkill(id: "addition", name: "Addition", band: .early),
        MathSkill(id: "subtraction", name: "Subtraction", band: .early),
        MathSkill(id: "multiplication", name: "Multiplication", band: .upper),
        MathSkill(id: "division", name: "Division", band: .upper),
        MathSkill(id: "fractions", name: "Fractions", band: .teen),
        MathSkill(id: "decimals", name: "Decimals", band: .teen),
        MathSkill(id: "geometry", name: "Geometry", band: .teen),
        MathSkill(id: "algebra", name: "Algebra", band: .adult),
        MathSkill(id: "precalculus", name: "Precalculus", band: .adult),
    ]
}
