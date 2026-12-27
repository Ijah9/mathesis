# Mathesis Release Notes

## 0.2.0 (2026-12-27)

- Explicit/consistent answer submission: free-form now has a Submit button + Enter hint; keypad shows Submit/Clear; input is disabled during feedback pause.
- Review/redo wrong answers: missed problems are captured with your answer, correct answer, and explanation; review/retry from session end or Progress.
- Adaptive transparency & control: shows why a problem was selected (mode/skill/band/difficulty); per-skill Lock (focus adaptive practice) and Reset; avoids repeating the same prompt back-to-back.
- Accessibility: VoiceOver labels/hints for answer choices, keypad, and submit controls; larger keypad targets; clearer focusable controls.
- Progress persistence depth: completed session history saved locally (date/band/accuracy/time) with a simple trend chart; Reset progress control.
- Quality checks: added checks for no-immediate-repeat, missed-problem recording, session history/reset persistence, and solvable choices across generatable skills.
- Release hygiene: versioned bundle (CFBundleShortVersionString/CFBundleVersion), release notes; for distribution use Developer ID signing + notarization.

## 1.0 (initial)
- Initial Mathesis macOS app: band-aware adaptive math practice, OmniKit theming, matrix visuals, persistence, and headless checks.
