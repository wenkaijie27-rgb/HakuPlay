#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

VERSION=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --version)
      VERSION="${2:-}"
      shift 2
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 1
      ;;
  esac
done

if [[ -z "$VERSION" ]]; then
  VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$ROOT_DIR/Resources/Info.plist" 2>/dev/null || echo "0.5.0")"
fi

for plist in "$ROOT_DIR/Resources/Info.plist" "$ROOT_DIR/Resources/Info-Lite.plist"; do
  [[ "$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$plist")" == "$VERSION" ]] || {
    echo "Version mismatch between $plist and release tag $VERSION" >&2; exit 1;
  }
done

echo "==> Packaging Playfolio v${VERSION} release artifacts..."
STAGING_APPS="$ROOT_DIR/dist/.release-apps"
RELEASE_DIR="$ROOT_DIR/dist/release"
STAGING_ROOT="$ROOT_DIR/dist/.release-staging"
rm -rf "$RELEASE_DIR" "$STAGING_ROOT" "$STAGING_APPS"
mkdir -p "$RELEASE_DIR" "$STAGING_ROOT" "$STAGING_APPS"

"$ROOT_DIR/scripts/test.sh" --skip testLiveWineCrossoverInjectionProof
"$ROOT_DIR/scripts/build-app.sh" --adhoc --output-dir "$STAGING_APPS"
"$ROOT_DIR/scripts/build-app.sh" --lite-intel --adhoc --output-dir "$STAGING_APPS"

package_target() {
  local app_name="$1"
  local base_slug="$2"
  local vol_name="$3"
  local app_path="$STAGING_APPS/$app_name"

  if [[ ! -d "$app_path" ]]; then
    echo "Error: Missing app bundle at $app_path" >&2
    exit 1
  fi

  local zip_path="$RELEASE_DIR/${base_slug}.zip"
  echo "==> Creating ZIP: $zip_path"
  ditto -c -k --sequesterRsrc --keepParent "$app_path" "$zip_path"

  local dmg_stage="$STAGING_ROOT/$base_slug"
  local dmg_path="$RELEASE_DIR/${base_slug}.dmg"
  mkdir -p "$dmg_stage"
  cp -R "$app_path" "$dmg_stage/$app_name"
  ln -s /Applications "$dmg_stage/Applications"

  echo "==> Creating DMG: $dmg_path"
  hdiutil create \
    -volname "$vol_name" \
    -srcfolder "$dmg_stage" \
    -ov \
    -format UDZO \
    "$dmg_path" >/dev/null
}

package_target "Playfolio.app" "Playfolio-${VERSION}-arm64-macOS27" "Playfolio ${VERSION}"
package_target "Playfolio Lite.app" "Playfolio-Lite-${VERSION}-x86_64-macOS26" "Playfolio Lite ${VERSION}"

rm -rf "$STAGING_ROOT" "$STAGING_APPS"

echo "==> Generating SHA256SUMS.txt..."
(
  cd "$RELEASE_DIR"
  shasum -a 256 *.dmg *.zip > SHA256SUMS.txt
)

echo "==> Release artifacts ready in $RELEASE_DIR:"
ls -lh "$RELEASE_DIR"
cat "$RELEASE_DIR/SHA256SUMS.txt"
