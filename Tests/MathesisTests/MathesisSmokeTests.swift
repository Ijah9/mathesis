import XCTest

/// XCTest scaffold for Mathesis.
/// Note: this repo's primary headless checks run via ./check.sh (no Xcode required).
/// Run these in Xcode or with xcodebuild when XCTest/tooling is available.
final class MathesisSmokeTests: XCTestCase {
    func testBandBonusMonotonic() {
        let bands = AgeBand.allCases
        for i in 1..<bands.count {
            XCTAssertGreaterThanOrEqual(Difficulty.bandBonus(for: bands[i]), Difficulty.bandBonus(for: bands[i-1]))
        }
    }

    func testRecommendedDifficultyMonotonic() {
        let bands = AgeBand.allCases
        for i in 1..<bands.count {
            XCTAssertGreaterThanOrEqual(Difficulty.recommended(for: bands[i]).multiplier, Difficulty.recommended(for: bands[i-1]).multiplier)
        }
    }

    func testAdaptiveSeed() {
        var engine = AdaptiveEngine()
        engine.seed(for: .upper)
        XCTAssertGreaterThanOrEqual(engine.accuracy(skillId: "counting") ?? 0, 0.85)
        XCTAssertNil(engine.accuracy(skillId: "algebra"))
    }

    func testChoicesContainAnswer() throws {
        let skill = try XCTUnwrap(MathSkillCatalog.all.first(where: { $0.id == "addition" }))
        let p = try XCTUnwrap(ProblemGenerator.generate(skill: skill, difficulty: .normal, band: .upper))
        XCTAssertEqual(p.choices.count, 4)
        XCTAssertTrue(p.choices.contains(p.answer))
        XCTAssertEqual(Set(p.choices).count, p.choices.count)
    }
}
