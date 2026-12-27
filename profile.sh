#!/usr/bin/env bash
# Profile Mathesis build/launch/session-start timings.
set -euo pipefail
cd "$(dirname "$0")"

echo "==> Mathesis profile"
echo "date: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
echo "host: $(uname -m) $(sw_vers -productVersion 2>/dev/null || true)"

# 1) Headless check/compile timing (model + checks)
echo ""
echo "==> Headless check timing"
time_start=$(python3 - <<'PY'
import time; print(time.time())
PY
)
./check.sh >/tmp/mathesis-check-profile.log 2>&1
time_end=$(python3 - <<'PY'
import time; print(time.time())
PY
)
python3 - <<PY
s=float("$time_start"); e=float("$time_end")
print(f"check_seconds={e-s:.3f}")
PY

# 2) Build timing (incremental)
echo ""
echo "==> Build timing (incremental, no-check)"
time_start=$(python3 - <<'PY'
import time; print(time.time())
PY
)
./build.sh --no-check >/tmp/mathesis-build-profile.log 2>&1
time_end=$(python3 - <<'PY'
import time; print(time.time())
PY
)
python3 - <<PY
s=float("$time_start"); e=float("$time_end")
print(f"build_seconds={e-s:.3f}")
PY

# 3) Launch timing
APP="/Applications/Mathesis.app"
if [[ ! -d "$APP" ]]; then APP="Mathesis.app"; fi
if [[ -d "$APP" ]]; then
  echo ""
  echo "==> Launch timing"
  pkill -f "Mathesis.app/Contents/MacOS/Mathesis" 2>/dev/null || true
  sleep 0.2
  t0=$(python3 - <<'PY'
import time; print(time.time())
PY
)
  open "$APP"
  # wait for process
  for i in {1..50}; do
    if pgrep -f "Mathesis.app/Contents/MacOS/Mathesis" >/dev/null 2>&1; then
      t1=$(python3 - <<'PY'
import time; print(time.time())
PY
)
      python3 - <<PY
print(f"launch_to_process_seconds={float("$t1")-float("$t0"):.3f}")
PY
      break
    fi
    sleep 0.1
  done
  osascript -e 'tell application "Mathesis" to quit' >/dev/null 2>&1 || true
fi

# 4) Session-start micro-benchmark (controller init + first problem)
echo ""
echo "==> Session-start benchmark"
OMNI_KIT_SRC=""
for candidate in "$PWD/../OmniKit/Sources/OmniKit" "/Users/jahviwoicloud.com/Documents/Default Project/OmniKit/Sources/OmniKit"; do
  if [ -d "$candidate" ]; then OMNI_KIT_SRC="$candidate"; break; fi
done
if [ -n "$OMNI_KIT_SRC" ]; then
  TMPDIR_B="$(mktemp -d /tmp/mathesis-prof.XXXXXX)"
  cat > "$TMPDIR_B/Profile.swift" <<'SWIFT'
import Foundation
@main
struct P {
  static func main() {
    let t0 = Date()
    let suite = "math-game-profile-\(UUID().uuidString)"
    let c = MathGameController(storeSuiteName: suite)
    let t1 = Date()
    _ = c.currentProblem
    let t2 = Date()
    print(String(format: "controller_init_seconds=%.4f", t1.timeIntervalSince(t0)))
    print(String(format: "first_problem_ready_seconds=%.4f", t2.timeIntervalSince(t0)))
    GameSessionStore.removeStoredSession(suiteName: suite)
  }
}
SWIFT
  SOURCES=()
  while IFS= read -r f; do
    case "$f" in
      */MathGameApp.swift) ;; # exclude app @main
      *) SOURCES+=("$f") ;;
    esac
  done < <(find Sources "$OMNI_KIT_SRC" -name '*.swift' | sort)
  swiftc -O -swift-version 5 -parse-as-library -target "$(uname -m)-apple-macosx14.0" "${SOURCES[@]}" "$TMPDIR_B/Profile.swift" -o "$TMPDIR_B/prof" >/tmp/mathesis-prof-build.log 2>&1 && "$TMPDIR_B/prof" || echo "session-start benchmark failed (see /tmp/mathesis-prof-build.log)"
  rm -rf "$TMPDIR_B"
fi

echo ""
echo "==> Done"

