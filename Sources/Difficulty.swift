import Foundation

// Changeable difficulty mode.

enum Difficulty: String, CaseIterable, Codable, Hashable {
    case easy
    case normal
    case hard

    var label: String {
        switch self {
        case .easy: return "Easy"
        case .normal: return "Normal"
        case .hard: return "Hard"
        }
    }

    /// Scales numeric ranges.
    var multiplier: Int {
        switch self {
        case .easy: return 1
        case .normal: return 2
        case .hard: return 3
        }
    }

    /// Recommended base difficulty for an age band (rises with age).
    static func recommended(for band: AgeBand) -> Difficulty {
        switch band {
        case .toddler: return .easy
        case .early: return .easy
        case .upper: return .normal
        case .teen: return .hard
        case .adult: return .hard
        }
    }

    /// Extra range added on top of the base difficulty for an age band.
    /// Ensures difficulty rises as the age band rises, even when the same
    /// manual difficulty is selected.
    static func bandBonus(for band: AgeBand) -> Int {
        switch band {
        case .toddler: return 0
        case .early: return 1
        case .upper: return 2
        case .teen: return 3
        case .adult: return 4
        }
    }
}
