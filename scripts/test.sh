#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

TESTING_PLUGIN="/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib"

if [[ "$(xcode-select -p 2>/dev/null || true)" == "/Library/Developer/CommandLineTools" && -f "$TESTING_PLUGIN" ]]; then
  exec swift test -Xswiftc -load-plugin-library -Xswiftc "$TESTING_PLUGIN" "$@"
else
  exec swift test "$@"
fi
