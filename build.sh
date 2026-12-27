#!/usr/bin/env bash
# Build the math-game-app (produces the .app bundle; headless checks live in check.sh).
set -euo pipefail
cd "$(dirname "$0")"

mkdir -p build

CLEAN=0
RUN_CHECKS=1
for arg in "$@"; do
  case "$arg" in
    --clean) CLEAN=1 ;;
    --no-check) RUN_CHECKS=0 ;;
  esac
done

if [[ "$CLEAN" == "1" ]]; then
  echo "==> Clean build"
  rm -rf build .build
fi

if [[ "$RUN_CHECKS" == "1" ]]; then
  echo "==> Running headless checks (all phases / adaptive / persistence)..."
  ./check.sh
fi

OMNI_KIT_SRC=""
for candidate in "$PWD/../OmniKit/Sources/OmniKit" "/Users/jahviwoicloud.com/Documents/Default Project/OmniKit/Sources/OmniKit"; do
  if [ -d "$candidate" ]; then OMNI_KIT_SRC="$candidate"; break; fi
done
if [ -z "$OMNI_KIT_SRC" ]; then
  echo "error: OmniKit sources not found (expected ../OmniKit/Sources/OmniKit or /Users/jahviwoicloud.com/Documents/Default Project/OmniKit/Sources/OmniKit)" >&2
  exit 1
fi

SOURCES=()
while IFS= read -r f; do SOURCES+=("$f"); done < <(find Sources "$OMNI_KIT_SRC" -name '*.swift' | sort)

# Incremental-ish: skip recompiling when inputs unchanged.
BUILD_STAMP="build/.build-stamp"
INPUT_HASH="$( (printf '%s\n' "${SOURCES[@]}"; cat build.sh; sw_vers -productVersion 2>/dev/null || true) | shasum -a 256 | awk '{print $1}' )"
if [[ -x build/math-game-app && -f "$BUILD_STAMP" ]] && [[ "$(cat "$BUILD_STAMP" 2>/dev/null || true)" == "$INPUT_HASH" ]]; then
  echo "==> Build up to date (inputs unchanged); skipping compile. Use --clean to force rebuild."
else
  swiftc \
    -O -swift-version 5 -parse-as-library \
    -target "$(uname -m)-apple-macosx14.0" \
    "${SOURCES[@]}" \
    -o build/math-game-app
  echo "$INPUT_HASH" > "$BUILD_STAMP"
fi

# Assemble the .app bundle.
APP_NAME="Mathesis"
BUNDLE="${APP_NAME}.app"
rm -rf "${BUNDLE}"
mkdir -p "${BUNDLE}/Contents/MacOS" "${BUNDLE}/Contents/Resources"
cp build/math-game-app "${BUNDLE}/Contents/MacOS/${APP_NAME}"
if [ -f "Assets/AppIcon.icns" ]; then
  cp "Assets/AppIcon.icns" "${BUNDLE}/Contents/Resources/AppIcon.icns"
fi

cat > "${BUNDLE}/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleExecutable</key>
	<string>Mathesis</string>
	<key>CFBundleIdentifier</key>
	<string>com.omnigames.mathesis</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>Mathesis</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>0.2.0</string>
	<key>CFBundleVersion</key>
	<string>2</string>
	<key>LSMinimumSystemVersion</key>
	<string>14.0</string>
	<key>NSHighResolutionCapable</key>
	<true/>
	<key>CFBundleIconFile</key>
	<string>AppIcon</string>
</dict>
</plist>
PLIST

# Ad-hoc sign the bundle (same approach as omni-bot-native).
if command -v codesign >/dev/null 2>&1; then
  codesign --force --sign - "${BUNDLE}"
else
  echo "warning: codesign not found; bundle left unsigned" >&2
fi

INSTALL=0
SMOKE=0
for arg in "$@"; do
  case "$arg" in
    --install) INSTALL=1 ;;
    --smoke) SMOKE=1 ;;
  esac
done

if [[ "$INSTALL" == "1" ]]; then
  dest="/Applications/${BUNDLE}"
  rm -rf "$dest"
  cp -R "${BUNDLE}" "$dest"
  echo "Installed: $dest"
fi

echo "Built: ${BUNDLE}"

if [[ "$SMOKE" == "1" ]]; then
  # mdfind/launch smoke check (opt-in: actually launches the app).
  BUNDLE_ID="com.omnigames.mathesis"
  APP_PATH=""
  if [[ -d "/Applications/${BUNDLE}" ]]; then
    APP_PATH="/Applications/${BUNDLE}"
  elif [[ -d "${BUNDLE}" ]]; then
    APP_PATH="$(cd "$(dirname "${BUNDLE}")" && pwd)/${BUNDLE}"
  fi

  echo "Smoke: looking up ${BUNDLE_ID} via mdfind..."
  MDFIND_RESULT="$(mdfind "kMDItemCFBundleIdentifier == '${BUNDLE_ID}'" 2>/dev/null | head -1 || true)"
  if [[ -n "$MDFIND_RESULT" ]]; then
    echo "Smoke: mdfind found: ${MDFIND_RESULT}"
  else
    echo "Smoke: mdfind found no indexed match for ${BUNDLE_ID} (Spotlight index may lag; falling back to path)" >&2
  fi

  LAUNCH_PATH="${MDFIND_RESULT:-$APP_PATH}"
  if [[ -z "$LAUNCH_PATH" || ! -d "$LAUNCH_PATH" ]]; then
    echo "Smoke: no app bundle found to launch" >&2
    exit 1
  fi

  echo "Smoke: launching ${LAUNCH_PATH}"
  open "$LAUNCH_PATH"
  sleep 2
  # Verify process is up, then quit (smoke check).
  if pgrep -f "${APP_NAME}.app/Contents/MacOS/${APP_NAME}" >/dev/null 2>&1; then
    echo "Smoke: process is running."
    osascript -e 'tell application "Mathesis" to quit' >/dev/null 2>&1 || true
    echo "Smoke: quit signal sent."
  else
    echo "Smoke: process not detected after launch." >&2
    exit 1
  fi
fi
