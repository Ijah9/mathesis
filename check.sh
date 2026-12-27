#!/usr/bin/env bash
# Headless checks: compiles the model sources (excluding Sources/Views/,
# which need SwiftUI and cannot run headlessly) together with the OmniKit
# sources and the check runner, then runs them.
set -euo pipefail
cd "$(dirname "$0")"

mkdir -p build

OMNI_KIT_SRC=""
for candidate in "$PWD/../OmniKit/Sources/OmniKit" "/Users/jahviwoicloud.com/Documents/Default Project/OmniKit/Sources/OmniKit"; do
  if [ -d "$candidate" ]; then OMNI_KIT_SRC="$candidate"; break; fi
done
if [ -z "$OMNI_KIT_SRC" ]; then
  echo "error: OmniKit sources not found (expected ../OmniKit/Sources/OmniKit or /Users/jahviwoicloud.com/Documents/Default Project/OmniKit/Sources/OmniKit)" >&2
  exit 1
fi

SOURCES=()
while IFS= read -r f; do SOURCES+=("$f"); done < <(find Sources "$OMNI_KIT_SRC" -name '*.swift' ! -path 'Sources/Views/*' | sort)
CHECK="$PWD/Tools/logic-check.swift"

swiftc -O -swift-version 5 -parse-as-library \
  "${SOURCES[@]}" "$CHECK" \
  -o build/math-game-check

./build/math-game-check
