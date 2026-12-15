#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

LITE_INTEL=false
ADHOC_ONLY=false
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

if [[ "$ADHOC_ONLY" == true ]]; then
  echo "==> Ad-hoc codesigning & verifying $APP_BUNDLE..."
  codesign --force --deep --sign - "$APP_BUNDLE"
else
  KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"
  SIGN_ID="$(resolve_signing_identity || true)"
  if [[ -n "$SIGN_ID" ]]; then
    echo "==> Persistent codesigning ($SIGN_CN / $SIGN_ID) & verifying $APP_BUNDLE..."
    codesign --force --sign "$SIGN_ID" --keychain "$KEYCHAIN" "$MACOS_DIR/HakuPlay"
    codesign --force --sign "$SIGN_ID" --keychain "$KEYCHAIN" "$APP_BUNDLE"
  else
    echo "==> Keychain identity unavailable; falling back to ad-hoc signing $APP_BUNDLE..."
    codesign --force --deep --sign - "$APP_BUNDLE"
  fi
fi

codesign --verify --deep --strict "$APP_BUNDLE"

echo "==> Bundle ready:"
file "$MACOS_DIR/HakuPlay"
du -sh "$APP_BUNDLE"
echo "Path: $APP_BUNDLE"
