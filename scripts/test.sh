#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

"$ROOT_DIR/scripts/build-companion.sh"
COMPANION_DYLIB="$ROOT_DIR/.build/companion/libHakuCompanion.dylib"

TESTING_PLUGIN="/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib"

export HAKU_COMPANION_DYLIB="$COMPANION_DYLIB"

if [[ "$(xcode-select -p 2>/dev/null || true)" == "/Library/Developer/CommandLineTools" && -f "$TESTING_PLUGIN" ]]; then
  exec swift test -Xswiftc -load-plugin-library -Xswiftc "$TESTING_PLUGIN" "$@"
else
  exec swift test "$@"
fi
