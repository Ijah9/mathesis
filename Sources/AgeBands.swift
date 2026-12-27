import Foundation

// Phase 2 — Age bands and input modes.
// Design rules (from the research): toddlers/preschool use big-button multiple
// choice; upper elementary uses a numeric keypad; teens/adults get free-form
// input. Sessions are short (5–10 min for ages 5–7, 10–15 min for ages 8–11).

enum InputMode: String, CaseIterable, Hashable {
    case multipleChoice
    case numericKeypad
    case freeForm
}

enum AgeBand: String, CaseIterable, Hashable, Codable {
    case toddler
    case early
    case upper
    case teen
    case adult

    var index: Int {
        switch self {
        case .toddler: return 0
        case .early: return 1
        case .upper: return 2
        case .teen: return 3
        case .adult: return 4
        }
    }

    /// Skills suitable for this band: same band, one band below, and one band above (stretch),
    /// but never wildly out of range (toddlers won't see algebra; adults won't be stuck on counting).
    func allowsSkillBand(_ skillBand: AgeBand) -> Bool {
        let diff = skillBand.index - self.index
        if self == .toddler { return diff <= 1 }          // toddler + early
        if self == .early { return diff >= -1 && diff <= 1 }
        if self == .upper { return diff >= -1 && diff <= 1 }
        if self == .teen { return diff >= -1 && diff <= 1 }
        // adult: upper/teen/adult
        return diff >= -2 && diff <= 0
    }
}

struct AgeBandInfo {
    let id: AgeBand
    let label: String
    let minAge: Int
    let maxAge: Int?
    let inputMode: InputMode
    let sessionMinutes: Int
}

enum AgeBandCatalog {
    static let all: [AgeBandInfo] = [
        AgeBandInfo(id: .toddler, label: "Toddler", minAge: 2, maxAge: 4, inputMode: .multipleChoice, sessionMinutes: 5),
        AgeBandInfo(id: .early, label: "Early", minAge: 5, maxAge: 7, inputMode: .multipleChoice, sessionMinutes: 10),
        AgeBandInfo(id: .upper, label: "Upper", minAge: 8, maxAge: 10, inputMode: .numericKeypad, sessionMinutes: 15),
        AgeBandInfo(id: .teen, label: "Teen", minAge: 11, maxAge: 14, inputMode: .freeForm, sessionMinutes: 15),
        AgeBandInfo(id: .adult, label: "Adult", minAge: 15, maxAge: nil, inputMode: .freeForm, sessionMinutes: 20),
    ]
}
