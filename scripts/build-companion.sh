#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$ROOT_DIR/Sources/HakuCompanion/HakuCompanion.m"
OUT_DIR="${PLAYFOLIO_COMPANION_DIR:-$ROOT_DIR/.build/companion}"
OUT_DYLIB="$OUT_DIR/libHakuCompanion.dylib"

mkdir -p "$OUT_DIR"

TMP_ARM64="$OUT_DIR/libHakuCompanion.arm64.dylib"
TMP_X86_64="$OUT_DIR/libHakuCompanion.x86_64.dylib"

COMMON_FLAGS=(
  -dynamiclib
  -fobjc-arc
  -O2
  -Wall
  -Wno-deprecated-declarations
  -I"$ROOT_DIR/Sources/HakuCompanion"
  -install_name "@rpath/libHakuCompanion.dylib"
  -framework AppKit
  -framework Foundation
  -framework CoreGraphics
  -framework QuartzCore
  -framework IOSurface
  -framework AudioToolbox
  -framework AudioUnit
  -framework CoreAudio
  -framework OpenGL
  -framework Metal
  -weak_framework MetalFX
)

clang -arch arm64  -mmacosx-version-min=14.0 "${COMMON_FLAGS[@]}" "$SRC" -o "$TMP_ARM64"
clang -arch x86_64 -mmacosx-version-min=13.0 "${COMMON_FLAGS[@]}" "$SRC" -o "$TMP_X86_64"

lipo -create "$TMP_ARM64" "$TMP_X86_64" -output "$OUT_DYLIB"
rm -f "$TMP_ARM64" "$TMP_X86_64"
codesign --force --sign - "$OUT_DYLIB" >/dev/null 2>&1 || true

echo "==> Built Universal HakuCompanion:"
lipo -info "$OUT_DYLIB"
