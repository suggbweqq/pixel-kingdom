#!/usr/bin/env bash
set -euo pipefail

# PIXEL KINGDOM: THE LOST CROWN — Builds Debug & Signed Release ARM64-v8a APKs
PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$PROJECT_DIR/build"
KEYSTORE="$PROJECT_DIR/android/release.keystore"
KEY_ALIAS="${KEY_ALIAS:-pixelkingdom}"
KEY_PASS="${KEY_PASS:-PixelKingdom2026!}"
GODOT_BIN="${GODOT_BIN:-godot4}"

mkdir -p "$BUILD_DIR" "$PROJECT_DIR/android"

if ! command -v "$GODOT_BIN" >/dev/null 2>&1; then
  if command -v godot >/dev/null 2>&1; then
    GODOT_BIN="godot"
  else
    echo "ERROR: Godot 4.3 binary not found."
    exit 1
  fi
fi

if [ ! -f "$KEYSTORE" ]; then
  echo "Generating release keystore at $KEYSTORE ..."
  keytool -genkeypair -v \
    -keystore "$KEYSTORE" \
    -alias "$KEY_ALIAS" \
    -keyalg RSA -keysize 2048 -validity 10000 \
    -storepass "$KEY_PASS" -keypass "$KEY_PASS" \
    -dname "CN=Pixel Kingdom Studio, OU=Games, O=Pixel Kingdom, L=Global, S=NA, C=US"
fi

echo "Importing project resources..."
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --import

DEBUG_KEYSTORE="$HOME/.android/debug.keystore"
if [ ! -f "$DEBUG_KEYSTORE" ]; then
  mkdir -p "$HOME/.android"
  echo "Generating debug keystore at $DEBUG_KEYSTORE ..."
  keytool -genkeypair -v \
    -keystore "$DEBUG_KEYSTORE" \
    -alias androiddebugkey \
    -keyalg RSA -keysize 2048 -validity 10000 \
    -storepass android -keypass android \
    -dname "CN=Android Debug, O=Android, C=US"
fi

echo "Cleaning stray Godot .import files from android/build/res..."
touch "$PROJECT_DIR/android/build/.gdignore" 2>/dev/null || true
find "$PROJECT_DIR/android/build/res" -name "*.import" -delete 2>/dev/null || true

echo "Exporting signed ARM64-v8a RELEASE APK..."
GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KEYSTORE" \
GODOT_ANDROID_KEYSTORE_RELEASE_USER="$KEY_ALIAS" \
GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$KEY_PASS" \
"$GODOT_BIN" --headless --path "$PROJECT_DIR" \
  --export-release "Android" "$BUILD_DIR/PIXEL_KINGDOM_release.apk" || {
    echo "Release export failed; re-running with --verbose for diagnostics..."
    GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KEYSTORE" \
    GODOT_ANDROID_KEYSTORE_RELEASE_USER="$KEY_ALIAS" \
    GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$KEY_PASS" \
    "$GODOT_BIN" --headless --verbose --path "$PROJECT_DIR" \
      --export-release "Android" "$BUILD_DIR/PIXEL_KINGDOM_release.apk" | tail -n 60
    exit 1
  }

find "$PROJECT_DIR/android/build/res" -name "*.import" -delete 2>/dev/null || true
echo "Exporting ARM64-v8a DEBUG APK..."
GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$DEBUG_KEYSTORE" \
GODOT_ANDROID_KEYSTORE_DEBUG_USER="androiddebugkey" \
GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD="android" \
"$GODOT_BIN" --headless --path "$PROJECT_DIR" \
  --export-debug "Android" "$BUILD_DIR/PIXEL_KINGDOM_debug.apk"

ls -lh "$BUILD_DIR"/*.apk
if command -v apksigner >/dev/null 2>&1; then
  echo "=== Verifying Release APK Signature ==="
  apksigner verify --verbose "$BUILD_DIR/PIXEL_KINGDOM_release.apk"
fi
if command -v unzip >/dev/null 2>&1; then
  echo "=== Release APK Architectures ==="
  unzip -l "$BUILD_DIR/PIXEL_KINGDOM_release.apk" | grep "lib/" || true
  echo "=== Debug APK Architectures ==="
  unzip -l "$BUILD_DIR/PIXEL_KINGDOM_debug.apk" | grep "lib/" || true
fi
