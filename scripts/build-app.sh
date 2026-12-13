#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

LITE_INTEL=false
while [[ $# -gt 0 ]]; do
  case "$1" in
    --lite-intel)
      LITE_INTEL=true
      shift
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 1
      ;;
  esac
done

RESOURCES_DIR="$ROOT_DIR/Resources"
ICNS_FILE="$RESOURCES_DIR/AppIcon.icns"

if [[ ! -f "$ICNS_FILE" ]]; then
  echo "==> Generating Liquid Glass AppIcon.icns..."
  swift "$RESOURCES_DIR/generate_icon.swift" "$ICNS_FILE"
fi

DIST_DIR="$ROOT_DIR/dist"
mkdir -p "$DIST_DIR"

if [[ "$LITE_INTEL" == true ]]; then
  APP_DISPLAY_NAME="HakuPlay Lite.app"
  INFO_PLIST="$RESOURCES_DIR/Info-Lite.plist"
  ARCH_FLAG="x86_64"
  echo "==> Building Intel Lite release binary (x86_64, macOS 26)..."
  swift build -c release --arch "$ARCH_FLAG" --product HakuPlay
  BIN_DIR="$(swift build -c release --arch "$ARCH_FLAG" --show-bin-path)"
else
  APP_DISPLAY_NAME="HakuPlay.app"
  INFO_PLIST="$RESOURCES_DIR/Info.plist"
  ARCH_FLAG="arm64"
  echo "==> Building Apple Silicon release binary (arm64, macOS 27)..."
  swift build -c release --arch "$ARCH_FLAG" --product HakuPlay
  BIN_DIR="$(swift build -c release --arch "$ARCH_FLAG" --show-bin-path)"
fi

EXECUTABLE="$BIN_DIR/HakuPlay"
if [[ ! -f "$EXECUTABLE" ]]; then
  echo "Error: Built executable not found at $EXECUTABLE" >&2
  exit 1
fi

APP_BUNDLE="$DIST_DIR/$APP_DISPLAY_NAME"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
BUNDLE_RESOURCES_DIR="$CONTENTS_DIR/Resources"

echo "==> Assembling $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$BUNDLE_RESOURCES_DIR"
cp -X "$EXECUTABLE" "$MACOS_DIR/HakuPlay"
chmod +x "$MACOS_DIR/HakuPlay"
cp -X "$INFO_PLIST" "$CONTENTS_DIR/Info.plist"
cp -X "$ICNS_FILE" "$BUNDLE_RESOURCES_DIR/AppIcon.icns"
xattr -cr "$APP_BUNDLE"

echo "==> Ad-hoc codesigning & verifying $APP_BUNDLE..."
codesign --force --deep --sign - "$APP_BUNDLE"
codesign --verify --deep --strict "$APP_BUNDLE"

echo "==> Bundle ready:"
file "$MACOS_DIR/HakuPlay"
du -sh "$APP_BUNDLE"
echo "Path: $APP_BUNDLE"
