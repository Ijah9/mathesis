# Mathesis (math-game-app)

Mathesis — a math game app for all age groups, built as a **phased build** with the
shared **OmniKit** theming integrated. No Xcode: sources are compiled with
`swiftc` (macOS CLT has no XCTest), and every phase ships with a headless
`@main` check runner.

Phases:

| Phase | File | What it adds |
|---|---|---|
| 0 | — | Project scaffold: `build.sh`, this README, `Tools/logic-check.swift` |
| 1 | `Sources/ThemeIntegration.swift` | OmniKit theming integration: bind the game to the active `ThemeDefinition` via `ThemeEngine`/`BuiltinThemes`; expose role hex values; validate themes with WCAG checks |
| 2 | `Sources/AgeBands.swift` | Age bands (toddler 2–4, early 5–7, upper 8–10, teen 11–14, adult 15+) with input modes (multiple choice / numeric keypad / free-form) and session length per research |
| 3 | `Sources/Skills.swift` | Skill catalog mapped to age bands (counting, addition, subtraction, multiplication, division, fractions, decimals, geometry, algebra, precalculus) |
| 4 | `Sources/AdaptiveEngine.swift` | Adaptive difficulty: per-skill rolling accuracy (last 10 responses), Zone-of-Proximal-Development selection (65–85% practice zone, step back below 50%, spaced review above 85%) |
| 5 | `Sources/ProblemGeneration.swift` | Procedural problem generation for the arithmetic skills (correct answers, operands within skill bounds) |
| 6 | `Sources/FeedbackPersistence.swift` | Feedback model (correct / incorrect with explanation) and device-local session persistence |
| 7 | `Sources/MathGameController.swift` | Game loop controller: `loadNext()` presents the next problem (adaptive engine + problem generator); `submit(answer:)` records the answer in the engine and session and stores feedback |

Two scripts:

- `./build.sh` — builds the app: compiles all of `Sources/` (model files +
  the SwiftUI views in `Sources/Views/`, plus the `@main` app entry) together
  with the shared OmniKit sources, then assembles the `Mathesis.app`
  bundle (executable + `Info.plist`).
- `./check.sh` — runs the headless checks: compiles only the model sources
  (excluding `Sources/Views/`, which need SwiftUI and cannot run
  headlessly) together with the OmniKit sources and `Tools/logic-check.swift`.
  Output: `build/math-game-check`.

```sh
cd math-game-app
./build.sh              # → Mathesis.app (bundle, macOS 14, ad-hoc signed)
./build.sh --install    # also copies to /Applications/Mathesis.app
./build.sh --install --smoke  # mdfind lookup + launch smoke check (actually opens the app)
./check.sh              # → 89 PASS checks, "all checks passed"
```

Open via Omni CLI (after this build/manifest): `omni app open mathesis`
(manifest entry added to OmniKit `AppManifest`: id `mathesis`, bundle
`com.omnigames.mathesis`).

## Release checklist

- `./check.sh` (all headless checks pass)
- `./build.sh --install --smoke` (mdfind + launch + process verify + quit)
- Confirm bundle id/signature: `codesign -dv "Mathesis.app"`
- For distribution outside local builds: use a stable signing identity + notarization (Apple Developer ID), keep `com.omnigames.mathesis` as the stable app ID.

Design rules implemented here (from the research report):

- Difficulty is matched to the learner, not the age: ZPD targeting, not
  fixed levels; speed is not the success measure for young kids.
- Input mode follows motor development: big-button multiple choice for
  toddlers/early, numeric keypad for upper elementary, free-form for
  teens/adults.
- Themes come from OmniKit roles; the game never hardcodes a palette.
- Difficulty is changeable (Easy/Normal/Hard) and scales operand ranges. Selecting a higher age band raises the recommended difficulty (and the problem range also gets a band bonus), so difficulty rises with age band.
- Math topic is changeable (Adaptive or a specific topic: counting, addition, subtraction, multiplication, division, fractions, decimals, geometry, algebra, precalculus).
- Matrix theme background (subtle digital-rain canvas) behind the game UI.
- Placement quick start seeds adaptive state (lower-band skills review-ready, current-band in-zone).
- Progress/parent view shows per-skill accuracy and strengths/needs-practice summary.
- Timer is gentle and hidden for toddler/early bands (no time-up pressure for pre-readers).
- Active session (problem/progress/timer) is persisted so learners can resume.
- Optional young-learner supports: read prompts aloud (TTS) and visual supports (objects/fraction bar) for toddler/early bands.

UI wiring: `BandInputHost` adapts to the band's input mode (big buttons for
toddler/early, keypad for upper, free-form for teen/adult) and reports the
chosen answer through `onAnswer`. `ContentView` binds to a
`MathGameController`: submitting an answer records it in the adaptive
engine and session, stores a `GameFeedback`, and a "Next" button loads the
next problem.
