#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

LITE_INTEL=false
ADHOC_ONLY=false
CUSTOM_DIST_DIR=""
SIGN_CN="HakuPlay Local Dev"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --lite-intel)
      LITE_INTEL=true
      shift
      ;;
    --adhoc)
      ADHOC_ONLY=true
      shift
      ;;
    --output-dir)
      [[ $# -ge 2 ]] || { echo "Missing value for --output-dir" >&2; exit 1; }
      CUSTOM_DIST_DIR="$2"
      shift 2
      ;;
    --output-dir=*)
      CUSTOM_DIST_DIR="${1#*=}"
      shift
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 1
      ;;
  esac
done

resolve_signing_identity() {
  local keychain="$HOME/Library/Keychains/login.keychain-db"
  local openssl_bin="/usr/bin/openssl"
  if [[ ! -x "$openssl_bin" ]]; then
    openssl_bin="$(command -v openssl || true)"
  fi
  local hash=""
  hash="$(security find-identity -p codesigning "$keychain" 2>/dev/null | awk -v cn="$SIGN_CN" '$0 ~ cn { print $2; exit }' || true)"
  if [[ -z "$hash" ]]; then
    hash="$(security find-identity -p codesigning 2>/dev/null | awk -v cn="$SIGN_CN" '$0 ~ cn { print $2; exit }' || true)"
  fi
  if [[ -z "$hash" ]]; then
    hash="$(security find-certificate -c "$SIGN_CN" -Z "$keychain" 2>/dev/null | awk '/SHA-1 hash:/ { print $3; exit }' || true)"
  fi
  if [[ -n "$hash" ]]; then
    printf '%s\n' "$hash"
    return 0
  fi

  local cert_tmp
  cert_tmp="$(mktemp -d)"
  cat > "$cert_tmp/ext.cnf" <<EOF
[ req ]
default_bits = 2048
distinguished_name = dn
x509_extensions = codesign_ext
prompt = no

[ dn ]
CN = $SIGN_CN
O = HakuPlay

[ codesign_ext ]
keyUsage = digitalSignature
extendedKeyUsage = codeSigning
basicConstraints = CA:false
subjectKeyIdentifier = hash
EOF
  if [[ -n "$openssl_bin" ]] && "$openssl_bin" req -x509 -newkey rsa:2048 -nodes \
      -keyout "$cert_tmp/key.pem" -out "$cert_tmp/cert.pem" \
      -days 3650 -config "$cert_tmp/ext.cnf" >/dev/null 2>&1; then
    if "$openssl_bin" pkcs12 -export -out "$cert_tmp/dev.p12" \
        -inkey "$cert_tmp/key.pem" -in "$cert_tmp/cert.pem" \
        -passout pass:hakuplay >/dev/null 2>&1 || \
       "$openssl_bin" pkcs12 -export -legacy -out "$cert_tmp/dev.p12" \
        -inkey "$cert_tmp/key.pem" -in "$cert_tmp/cert.pem" \
        -passout pass:hakuplay >/dev/null 2>&1; then
      if security import "$cert_tmp/dev.p12" \
          -k "$keychain" -P hakuplay -T /usr/bin/codesign -A >/dev/null 2>&1; then
        security add-trusted-cert -d -r trustRoot -p codeSign \
          -k "$keychain" "$cert_tmp/cert.pem" >/dev/null 2>&1 || true
        hash="$(security find-identity -p codesigning "$keychain" 2>/dev/null | awk -v cn="$SIGN_CN" '$0 ~ cn { print $2; exit }' || true)"
        if [[ -z "$hash" ]]; then
          hash="$(security find-certificate -c "$SIGN_CN" -Z "$keychain" 2>/dev/null | awk '/SHA-1 hash:/ { print $3; exit }' || true)"
        fi
      fi
    fi
  fi
  rm -rf "$cert_tmp"

  if [[ -n "$hash" ]]; then
    printf '%s\n' "$hash"
    return 0
  fi
  return 1
}

RESOURCES_DIR="$ROOT_DIR/Resources"
ICNS_FILE="$RESOURCES_DIR/AppIcon.icns"

# Canonical fallback icons must also work with only Command Line Tools installed.
for icon in "$ICNS_FILE" "$RESOURCES_DIR/AppIconNight.icns"; do
  [[ -s "$icon" ]] || { echo "Missing V7 icon: $icon" >&2; exit 1; }
done

if [[ -n "$CUSTOM_DIST_DIR" ]]; then
  if [[ "$CUSTOM_DIST_DIR" = /* ]]; then
    DIST_DIR="$CUSTOM_DIST_DIR"
  else
    DIST_DIR="$ROOT_DIR/$CUSTOM_DIST_DIR"
  fi
else
  DIST_DIR="$ROOT_DIR/dist"
fi
mkdir -p "$DIST_DIR"
if [[ "$LITE_INTEL" == true ]]; then
  APP_DISPLAY_NAME="Playfolio Lite.app"
  INFO_PLIST="$RESOURCES_DIR/Info-Lite.plist"
  ARCH_FLAG="x86_64"
else
  APP_DISPLAY_NAME="Playfolio.app"
  INFO_PLIST="$RESOURCES_DIR/Info.plist"
  ARCH_FLAG="arm64"
fi

# SwiftPM can share a release directory across --arch builds on the same host.
SCRATCH="$ROOT_DIR/.build/playfolio-$ARCH_FLAG"
export PLAYFOLIO_COMPANION_DIR="$SCRATCH/companion"
"$ROOT_DIR/scripts/build-companion.sh"
COMPANION_DYLIB="$PLAYFOLIO_COMPANION_DIR/libHakuCompanion.dylib"
BUILD_ARGS=(--scratch-path "$SCRATCH" --arch "$ARCH_FLAG" -c release)
swift build "${BUILD_ARGS[@]}" --product Playfolio
BIN_DIR="$(swift build "${BUILD_ARGS[@]}" --show-bin-path)"
EXECUTABLE="$BIN_DIR/Playfolio"
[[ "$(lipo -archs "$EXECUTABLE")" == "$ARCH_FLAG" ]] || { echo "Unexpected architecture for $APP_DISPLAY_NAME" >&2; exit 1; }
COMPANION_ARCHS="$(lipo -archs "$COMPANION_DYLIB")"
for arch in x86_64 arm64; do
  [[ " $COMPANION_ARCHS " == *" $arch "* ]] || { echo "Missing companion architecture: $arch" >&2; exit 1; }
done

APP_BUNDLE="$DIST_DIR/$APP_DISPLAY_NAME"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
FRAMEWORKS_DIR="$CONTENTS_DIR/Frameworks"
BUNDLE_RESOURCES_DIR="$CONTENTS_DIR/Resources"

echo "==> Assembling $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$FRAMEWORKS_DIR" "$BUNDLE_RESOURCES_DIR"
cp -X "$EXECUTABLE" "$MACOS_DIR/Playfolio"
chmod +x "$MACOS_DIR/Playfolio"
cp -X "$COMPANION_DYLIB" "$FRAMEWORKS_DIR/libHakuCompanion.dylib"
chmod +x "$FRAMEWORKS_DIR/libHakuCompanion.dylib"
cp -X "$INFO_PLIST" "$CONTENTS_DIR/Info.plist"
GIT_COMMIT="$(git -C "$ROOT_DIR" rev-parse --short=12 HEAD 2>/dev/null || echo "unknown")"
/usr/libexec/PlistBuddy -c "Delete :PlayfolioGitCommit" "$CONTENTS_DIR/Info.plist" >/dev/null 2>&1 || true
/usr/libexec/PlistBuddy -c "Add :PlayfolioGitCommit string $GIT_COMMIT" "$CONTENTS_DIR/Info.plist"
/usr/libexec/PlistBuddy -c "Delete :PlayfolioGitRepoURL" "$CONTENTS_DIR/Info.plist" >/dev/null 2>&1 || true
/usr/libexec/PlistBuddy -c "Add :PlayfolioGitRepoURL string https://github.com/wenkaijie27-rgb/HakuPlay" "$CONTENTS_DIR/Info.plist"
cp -X "$ICNS_FILE" "$BUNDLE_RESOURCES_DIR/AppIcon.icns"
cp -X "$RESOURCES_DIR/AppIconNight.icns" "$BUNDLE_RESOURCES_DIR/AppIconNight.icns"
# Full Xcode can embed layered Icon Composer renditions for system appearances.
if xcrun --find actool >/dev/null 2>&1; then
  min_os=$(/usr/libexec/PlistBuddy -c "Print :LSMinimumSystemVersion" "$INFO_PLIST")
  catalog=$(mktemp -d "$SCRATCH/icons.XXXXXX")
  if xcrun actool "$RESOURCES_DIR/AppIcon.icon" --compile "$catalog" --platform macosx \
       --target-device mac --minimum-deployment-target "$min_os" --app-icon AppIcon \
       --output-partial-info-plist "$catalog/partial.plist" && [[ -s "$catalog/Assets.car" ]]; then
    cp "$catalog/Assets.car" "$BUNDLE_RESOURCES_DIR/"
    /usr/libexec/PlistBuddy -c "Add :CFBundleIconName string AppIcon" "$CONTENTS_DIR/Info.plist"
  else
    echo "Using V7 ICNS fallback (asset catalog unavailable)." >&2
  fi
  rm -rf "$catalog"
fi
xattr -cr "$APP_BUNDLE"

if [[ "$ADHOC_ONLY" == true ]]; then
  echo "==> Ad-hoc codesigning & verifying $APP_BUNDLE..."
  codesign --force --sign - "$FRAMEWORKS_DIR/libHakuCompanion.dylib"
  codesign --force --deep --sign - "$APP_BUNDLE"
else
  KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"
  SIGN_ID="$(resolve_signing_identity || true)"
  if [[ -n "$SIGN_ID" ]]; then
    echo "==> Persistent codesigning ($SIGN_CN / $SIGN_ID) & verifying $APP_BUNDLE..."
    codesign --force --sign "$SIGN_ID" --keychain "$KEYCHAIN" "$FRAMEWORKS_DIR/libHakuCompanion.dylib"
    codesign --force --sign "$SIGN_ID" --keychain "$KEYCHAIN" "$MACOS_DIR/Playfolio"
    codesign --force --sign "$SIGN_ID" --keychain "$KEYCHAIN" "$APP_BUNDLE"
  else
    echo "==> Keychain identity unavailable; falling back to ad-hoc signing $APP_BUNDLE..."
    codesign --force --sign - "$FRAMEWORKS_DIR/libHakuCompanion.dylib"
    codesign --force --deep --sign - "$APP_BUNDLE"
  fi
fi

codesign --verify --deep --strict "$APP_BUNDLE"

echo "==> Bundle ready:"
file "$MACOS_DIR/Playfolio"
du -sh "$APP_BUNDLE"
echo "Path: $APP_BUNDLE"
