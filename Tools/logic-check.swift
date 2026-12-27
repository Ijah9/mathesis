import Foundation

// Headless checks for the math-game-app phased build (no XCTest).
// Covers Phase 1 (theme integration), Phase 2 (age bands), Phase 3 (skills),
// Phase 4 (adaptive engine), Phase 5 (problem generation) and Phase 6
// (feedback + persistence).

@main
struct MathGameCheck {
    static var failures = 0

    static func check(_ name: String, _ condition: Bool) {
        print("\(condition ? "PASS" : "FAIL")  \(name)")
        if !condition { failures += 1 }
    }

    static func band(_ id: AgeBand) -> AgeBandInfo {
        AgeBandCatalog.all.first { $0.id == id }!
    }

    static func main() {
        checkThemeIntegration()
        checkAgeBands()
        checkSkills()
        checkAdaptiveEngine()
        checkProblemGeneration()
        checkFeedbackPersistence()
        checkGameController()
        checkBandAwareAndPersistence()

        print(failures == 0 ? "\nall checks passed" : "\n\(failures) check(s) failed")
        if failures > 0 { exit(1) }
    }

    // MARK: Phase 1 — theme integration

    static func checkThemeIntegration() {
        let builtins = BuiltinThemes.all
        check("builtin catalog loads", !builtins.isEmpty)

        guard let first = builtins.first else {
            check("builtin catalog has a first theme", false)
            return
        }

        let boot = MathGameTheme.boot()
        check("boot theme matches engine current", boot.definition == ThemeEngine.shared.current)
        check("boot theme bg matches engine current",
              boot.bgHex == ThemeEngine.shared.current.hex(ThemeRole.bg))
        check("boot theme text matches engine current",
              boot.textHex == ThemeEngine.shared.current.hex(ThemeRole.text))

        for theme in builtins {
            check("builtin \(theme.id) is valid", MathGameTheme.isValid(theme))
            let facade = MathGameTheme(definition: theme)
            check("facade validate has no errors for \(theme.id)",
                  facade.validate().filter { $0.severity == .error }.isEmpty)
        }

        var broken = first
        broken.colors[ThemeRole.text] = nil
        check("theme missing text is invalid", !MathGameTheme.isValid(broken))
    }

    // MARK: Phase 2 — age bands

    static func checkAgeBands() {
        let bands = AgeBandCatalog.all
        check("five age bands", bands.count == 5)

        var previousMax: Int? = nil
        for band in bands {
            if let prev = previousMax {
                check("\(band.label) starts right after previous", band.minAge == prev + 1)
            }
            previousMax = band.maxAge
        }

        for band in bands where band.id == .toddler || band.id == .early {
            check("\(band.id.rawValue) uses multiple choice", band.inputMode == .multipleChoice)
        }
        check("upper uses numeric keypad", band(.upper).inputMode == .numericKeypad)
        for band in bands where band.id == .teen || band.id == .adult {
            check("\(band.id.rawValue) uses free-form", band.inputMode == .freeForm)
        }
        check("early session is 10 minutes", band(.early).sessionMinutes == 10)
        check("upper session is 15 minutes", band(.upper).sessionMinutes == 15)
    }

    // MARK: Phase 3 — skills

    static func checkSkills() {
        let ids = MathSkillCatalog.all.map(\.id)
        check("skill ids unique", Set(ids).count == ids.count)

        var bandIds = Set<AgeBand>()
        for skill in MathSkillCatalog.all { bandIds.insert(skill.band) }
        for band in AgeBand.allCases {
            check("\(band.rawValue) has at least one skill", bandIds.contains(band))
        }

        let byId = Dictionary(uniqueKeysWithValues: MathSkillCatalog.all.map { ($0.id, $0) })
        check("counting is toddler", byId["counting"]?.band == .toddler)
        check("addition is early", byId["addition"]?.band == .early)
        check("subtraction is early", byId["subtraction"]?.band == .early)
        check("multiplication is upper", byId["multiplication"]?.band == .upper)
        check("division is upper", byId["division"]?.band == .upper)
        check("fractions is teen", byId["fractions"]?.band == .teen)
        check("decimals is teen", byId["decimals"]?.band == .teen)
        check("geometry is teen", byId["geometry"]?.band == .teen)
        check("algebra is adult", byId["algebra"]?.band == .adult)
        check("precalculus is adult", byId["precalculus"]?.band == .adult)
    }

    // MARK: Phase 4 — adaptive engine

    static func checkAdaptiveEngine() {
        var engine = AdaptiveEngine()
        for _ in 0..<8 { engine.record(skillId: "addition", correct: true) }
        for _ in 0..<2 { engine.record(skillId: "addition", correct: false) }
        check("addition accuracy 0.8", abs((engine.accuracy(skillId: "addition") ?? -1) - 0.8) < 0.0001)
        check("addition in practice zone", engine.isInPracticeZone(skillId: "addition"))
        check("selectNextSkill returns addition", engine.selectNextSkill() == "addition")

        var stepBackEngine = AdaptiveEngine()
        for _ in 0..<5 { stepBackEngine.record(skillId: "subtraction", correct: false) }
        check("subtraction needs step back", stepBackEngine.needsStepBack(skillId: "subtraction"))
        check("selectNextSkill returns subtraction (step back)", stepBackEngine.selectNextSkill() == "subtraction")

        // Rolling window: 10 correct then 5 wrong -> accuracy 0.5
        var windowEngine = AdaptiveEngine()
        for _ in 0..<10 { windowEngine.record(skillId: "multiplication", correct: true) }
        for _ in 0..<5 { windowEngine.record(skillId: "multiplication", correct: false) }
        let windowAccuracy = windowEngine.accuracy(skillId: "multiplication") ?? -1
        check("rolling window caps at 10 (accuracy 0.5)", abs(windowAccuracy - 0.5) < 0.0001)

        // Every skill mastered -> nothing to practice, all ready for review
        var reviewEngine = AdaptiveEngine()
        for skill in MathSkillCatalog.all.map(\.id) {
            for _ in 0..<10 { reviewEngine.record(skillId: skill, correct: true) }
        }
        check("all ready for review", reviewEngine.selectNextSkill() == nil)
        check("selectReviewSkill returns a skill", reviewEngine.selectReviewSkill() != nil)
    }

    // MARK: Phase 5 — problem generation (difficulty + topics)

    static func checkProblemGeneration() {
        let byId = Dictionary(uniqueKeysWithValues: MathSkillCatalog.all.map { ($0.id, $0) })
        let allTopics = ["counting", "addition", "subtraction", "multiplication", "division", "fractions", "decimals", "geometry", "algebra", "precalculus"]

        for id in allTopics {
            guard let skill = byId[id] else { check("\(id) exists", false); continue }
            let gen = ProblemGenerator.generate(skill: skill, difficulty: .normal)
            check("\(id) generates", gen != nil)
        }

        // arithmetic correctness
        for id in ["addition", "subtraction", "multiplication", "division"] {
            guard let skill = byId[id] else { continue }
            var sawValid = true
            for _ in 0..<25 {
                guard let p = ProblemGenerator.generate(skill: skill, difficulty: .normal) else { sawValid = false; break }
                let ok: Bool
                switch id {
                case "addition": ok = p.answer == p.left + p.right
                case "subtraction": ok = p.answer == p.left - p.right && p.left > p.right
                case "multiplication": ok = p.answer == p.left * p.right
                case "division": ok = p.left % p.right == 0 && p.answer == p.left / p.right && p.right != 0
                default: ok = false
                }
                if !ok { sawValid = false; break }
            }
            check("\(id) generates valid problems", sawValid)
        }

        // difficulty changes range (easy vs hard addition max operand)
        guard let add = byId["addition"] else { return }
        var easyMax = 0
        var hardMax = 0
        for _ in 0..<60 {
            if let p = ProblemGenerator.generate(skill: add, difficulty: .easy, band: .toddler) { easyMax = max(easyMax, max(p.left, p.right)) }
            if let p = ProblemGenerator.generate(skill: add, difficulty: .hard, band: .toddler) { hardMax = max(hardMax, max(p.left, p.right)) }
        }
        check("hard difficulty reaches larger operands than easy", hardMax >= easyMax)
        check("easy addition within easy bound", easyMax <= 5 * (Difficulty.easy.multiplier + Difficulty.bandBonus(for: .toddler)))
        check("hard addition within hard bound", hardMax <= 5 * (Difficulty.hard.multiplier + Difficulty.bandBonus(for: .toddler)))

        // age band raises difficulty (same difficulty, higher band => larger range)
        var toddlerMax = 0
        var adultMax = 0
        for _ in 0..<80 {
            if let p = ProblemGenerator.generate(skill: add, difficulty: .normal, band: .toddler) { toddlerMax = max(toddlerMax, max(p.left, p.right)) }
            if let p = ProblemGenerator.generate(skill: add, difficulty: .normal, band: .adult) { adultMax = max(adultMax, max(p.left, p.right)) }
        }
        check("adult band allows larger operands than toddler band", adultMax >= toddlerMax)
        check("adult band reaches higher range", adultMax > 5 * (Difficulty.normal.multiplier + Difficulty.bandBonus(for: .toddler)))
        check("recommended difficulty rises with age band", Difficulty.recommended(for: .toddler) == .easy && Difficulty.recommended(for: .upper) == .normal && Difficulty.recommended(for: .adult) == .hard)

        // monotonicity across all bands
        let bands = AgeBand.allCases
        var bandBonusMonotonic = true
        var recommendedMonotonic = true
        for i in 1..<bands.count {
            if Difficulty.bandBonus(for: bands[i]) < Difficulty.bandBonus(for: bands[i-1]) { bandBonusMonotonic = false }
            if Difficulty.recommended(for: bands[i]).multiplier < Difficulty.recommended(for: bands[i-1]).multiplier { recommendedMonotonic = false }
        }
        check("band bonus monotonic across all bands", bandBonusMonotonic)
        check("recommended difficulty monotonic across all bands", recommendedMonotonic)

        // band change produces problems within the new (larger) range over a sample
        guard let addSkill = byId["addition"] else { return }
        for band in bands {
            var ok = true
            let maxAllowed = 5 * (Difficulty.normal.multiplier + Difficulty.bandBonus(for: band))
            for _ in 0..<30 {
                guard let p = ProblemGenerator.generate(skill: addSkill, difficulty: .normal, band: band) else { ok = false; break }
                if max(p.left, p.right) > maxAllowed { ok = false; break }
            }
            check("\(band.rawValue) band problems within range", ok)
        }

        // seed adaptive state from placement
        var seeded = AdaptiveEngine()
        seeded.seed(for: .upper)
        let countingAcc = seeded.accuracy(skillId: "counting") ?? 0
        let multiplicationAcc = seeded.accuracy(skillId: "multiplication") ?? 0
        let algebraAcc = seeded.accuracy(skillId: "algebra")
        check("seed: lower-band skill review-ready", countingAcc >= 0.85)
        check("seed: current-band skill in-zone", multiplicationAcc >= 0.65 && multiplicationAcc < 0.85)
        check("seed: higher-band skill unseeded", algebraAcc == nil)
    }

    // MARK: Phase 6 — feedback + persistence

    static func checkFeedbackPersistence() {
        let skill = MathSkillCatalog.all.first { $0.id == "addition" }!
        guard let problem = ProblemGenerator.generate(skill: skill) else {
            check("addition problem generates", false)
            return
        }

        let fbGood = GameFeedback.feedback(for: problem, isCorrect: true)
        check("correct feedback flagged correct", fbGood.isCorrect)
        check("correct feedback message", fbGood.message == "Correct!")

        let fbBad = GameFeedback.feedback(for: problem, isCorrect: false)
        check("wrong feedback flagged incorrect", !fbBad.isCorrect)
        check("wrong feedback explains", fbBad.explanation.contains("The correct answer is"))

        var session = GameSession()
        session.record(fbGood)
        session.record(fbBad)
        check("session totals", session.answered == 2 && session.correct == 1 && session.incorrect == 1)
        check("session accuracy", session.accuracy == 0.5)

        let testSuite = "math-game-app-check"
        GameSessionStore.save(session, suiteName: testSuite)
        let loaded = GameSessionStore.load(suiteName: testSuite)
        check("session persists", loaded?.answered == 2 && loaded?.correct == 1 && loaded?.incorrect == 1)

        GameSessionStore.removeStoredSession(suiteName: testSuite)
        check("session removed", GameSessionStore.load(suiteName: testSuite) == nil)
    }

    // MARK: Extra — band-aware adaptive, persistence, distractors

    static func checkBandAwareAndPersistence() {
        // band allowsSkillBand
        check("toddler allows toddler", AgeBand.toddler.allowsSkillBand(.toddler))
        check("toddler allows early (stretch)", AgeBand.toddler.allowsSkillBand(.early))
        check("toddler blocks algebra", !AgeBand.toddler.allowsSkillBand(.adult))
        check("adult allows teen", AgeBand.adult.allowsSkillBand(.teen))
        check("adult allows adult", AgeBand.adult.allowsSkillBand(.adult))
        check("adult blocks toddler", !AgeBand.adult.allowsSkillBand(.toddler))

        // band-aware adaptive selection stays in pool
        var engine = AdaptiveEngine()
        let pool = ProblemGenerator.generatableSkills.filter { AgeBand.toddler.allowsSkillBand($0.band) }.map(\.id)
        for _ in 0..<8 { engine.record(skillId: "counting", correct: true) }
        for _ in 0..<2 { engine.record(skillId: "counting", correct: false) }
        let pick = engine.selectNextSkill(from: pool)
        check("band-aware pick is from pool", pick == nil || pool.contains(pick!))

        // distractors: choices include answer and are unique
        guard let add = MathSkillCatalog.all.first(where: { $0.id == "addition" }),
              let p = ProblemGenerator.generate(skill: add, difficulty: .normal, band: .upper) else {
            check("addition problem for distractor check", false); return
        }
        check("choices include answer", p.choices.contains(p.answer))
        check("choices count 4", p.choices.count == 4)
        check("choices unique", Set(p.choices).count == p.choices.count)
        check("choices non-negative", p.choices.allSatisfy { $0 >= 0 })

        // settings/engine persistence
        let testSuite = "math-game-app-check"
        let settings = GameSettings(difficulty: .hard, selectedBand: .teen, selectedTopicId: "algebra", hasOnboarded: true)
        GameSessionStore.saveSettings(settings, suiteName: testSuite)
        let loadedSettings = GameSessionStore.loadSettings(suiteName: testSuite)
        check("settings persist", loadedSettings == settings)

        var e = AdaptiveEngine()
        e.record(skillId: "algebra", correct: true)
        GameSessionStore.saveEngine(e, suiteName: testSuite)
        let le = GameSessionStore.loadEngine(suiteName: testSuite)
        check("engine persists", le?.accuracy(skillId: "algebra") == e.accuracy(skillId: "algebra"))

        // active session snapshot
        guard let addSkill2 = MathSkillCatalog.all.first(where: { $0.id == "addition" }),
              let prob = ProblemGenerator.generate(skill: addSkill2, difficulty: .easy, band: .toddler) else {
            check("problem for snapshot", false); return
        }
        let snap = ActiveSessionSnapshot(session: GameSession(answered: 3, correct: 2, incorrect: 1), currentProblem: prob, sessionSecondsRemaining: 120, sessionEnded: false)
        GameSessionStore.saveActiveSession(snap, suiteName: testSuite)
        let loadedSnap = GameSessionStore.loadActiveSession(suiteName: testSuite)
        check("active session persists", loadedSnap == snap)

        // session history persistence
        let rec = SessionHistoryRecord(id: "r1", date: Date(timeIntervalSince1970: 100), band: .adult, difficulty: .hard, answered: 10, correct: 7, durationSeconds: 300)
        GameSessionStore.appendHistory(rec, suiteName: testSuite)
        let hist = GameSessionStore.loadHistory(suiteName: testSuite)
        check("history persists", hist.count == 1 && hist.first?.correct == 7)

        // reset progress clears history too
        GameSessionStore.resetProgress(suiteName: testSuite)
        check("history cleared by resetProgress", GameSessionStore.loadHistory(suiteName: testSuite).isEmpty)

        // missed problem recorded
        var session2 = GameSession()
        let missFb = GameFeedback.feedback(for: prob, isCorrect: false)
        session2.record(missFb, userAnswer: 42)
        check("missed problem recorded", session2.missed.count == 1 && session2.missed.first?.userAnswer == 42)

        GameSessionStore.removeStoredSession(suiteName: testSuite)
        check("settings cleared by remove", GameSessionStore.loadSettings(suiteName: testSuite) == nil)
        check("engine cleared by remove", GameSessionStore.loadEngine(suiteName: testSuite) == nil)
        check("active session cleared by remove", GameSessionStore.loadActiveSession(suiteName: testSuite) == nil)

        // all generatable skills produce a solvable problem per supported band
        var allSolvable = true
        for skill in ProblemGenerator.generatableSkills {
            let band = skill.band
            if let p = ProblemGenerator.generate(skill: skill, difficulty: .normal, band: band) {
                if p.choices.isEmpty || !p.choices.contains(p.answer) || Set(p.choices).count != p.choices.count { allSolvable = false }
            } else {
                allSolvable = false
            }
        }
        check("all generatable skills produce solvable choices", allSolvable)

        // persistence churn (snapshot/history/settings/engine) leaves no leftovers after remove
        let churnSuite = "math-game-app-check-churn"
        for i in 0..<50 {
            GameSessionStore.saveSettings(GameSettings(difficulty: .easy, selectedBand: .toddler, selectedTopicId: "counting", hasOnboarded: true), suiteName: churnSuite)
            var eng = AdaptiveEngine(); eng.record(skillId: "counting", correct: i % 2 == 0)
            GameSessionStore.saveEngine(eng, suiteName: churnSuite)
            GameSessionStore.saveActiveSession(ActiveSessionSnapshot(session: GameSession(answered: i, correct: i/2, incorrect: i-i/2), currentProblem: prob, sessionSecondsRemaining: 60, sessionEnded: false), suiteName: churnSuite)
            GameSessionStore.appendHistory(SessionHistoryRecord(id: "h\(i)", date: Date(timeIntervalSince1970: Double(i)), band: .toddler, difficulty: .easy, answered: 1, correct: 1, durationSeconds: 10), suiteName: churnSuite)
        }
        GameSessionStore.removeStoredSession(suiteName: churnSuite)
        let d = UserDefaults(suiteName: churnSuite)
        let leftovers = ["settings","engine","activeSession","sessionHistory"].compactMap { d?.object(forKey: $0) }
        check("persistence churn leaves no leftovers after remove", leftovers.isEmpty)
    }

    // MARK: Phase 7 — game loop controller

    static func checkGameController() {
        let testSuite = "math-game-app-check"
        GameSessionStore.removeStoredSession(suiteName: testSuite)
        let controller = MathGameController(storeSuiteName: testSuite)
        check("controller has a current problem", controller.currentProblem != nil)
        guard let problem = controller.currentProblem else { return }

        controller.submit(answer: problem.answer)
        check("correct submit sets feedback", controller.feedback?.isCorrect == true)
        check("session records one correct", controller.session.correct == 1)

        // move to next problem before second answer (submit is locked while feedback shown)
        controller.loadNext()
        guard let problem2 = controller.currentProblem else {
            check("problem after next", false); return
        }
        controller.submit(answer: problem2.answer + 99999)
        check("wrong submit feedback", controller.feedback?.isCorrect == false)
        check("session totals after two answers",
              controller.session.answered == 2 && controller.session.correct == 1)

        controller.loadNext()
        check("loadNext replaces the problem", controller.currentProblem != nil)

        // changeable topic
        controller.setTopic("multiplication")
        check("topic selection sticks", controller.selectedTopicId == "multiplication")
        check("topic produces multiplication problem", controller.currentProblem?.skill.id == "multiplication")

        // changeable difficulty
        controller.setDifficulty(.hard)
        check("difficulty selection sticks", controller.difficulty == .hard)
        check("problem exists after difficulty change", controller.currentProblem != nil)

        controller.setTopic(nil) // back to adaptive
        check("topic cleared", controller.selectedTopicId == nil)

        // band raises difficulty
        controller.setBand(.adult)
        check("band selection sticks", controller.selectedBand == .adult)
        check("adult band sets hard difficulty", controller.difficulty == .hard)
        controller.setBand(.toddler)
        check("toddler band sets easy difficulty", controller.difficulty == .easy)
        GameSessionStore.removeStoredSession(suiteName: testSuite)
    }
}
