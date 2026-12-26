#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="${OUT_DIR:-$ROOT_DIR/out/overlay_out}"
OVERLAY_SRC="$ROOT_DIR/system_mods/overlay/TR10RS1GoFrameworkOverlay"
WORK_DIR="$ROOT_DIR/work/overlay"

rm -rf "$WORK_DIR" "$OUT_DIR"
mkdir -p "$WORK_DIR" "$OUT_DIR"

# Prefer Android 11 (API 30) android.jar so Android 11 resource IDs (config_use16BitTaskSnapshotPixelFormat, etc.) resolve cleanly
ANDROID_JAR=""
for api in 30 31 32 33 34 29; do
  if [ -n "${ANDROID_HOME:-}" ] && [ -f "$ANDROID_HOME/platforms/android-$api/android.jar" ]; then
    ANDROID_JAR="$ANDROID_HOME/platforms/android-$api/android.jar"
    break
  fi
done
if [ -z "$ANDROID_JAR" ] && [ -n "${ANDROID_HOME:-}" ]; then
  ANDROID_JAR="$(find "$ANDROID_HOME/platforms" -name android.jar 2>/dev/null | sort -V | tail -n1 || true)"
fi
[ -n "$ANDROID_JAR" ] || { echo "Error: android.jar not found under ANDROID_HOME" >&2; exit 1; }

BT_DIR=""
if [ -n "${ANDROID_HOME:-}" ] && [ -d "$ANDROID_HOME/build-tools" ]; then
  BT_DIR="$(ls -1d "$ANDROID_HOME/build-tools/"* 2>/dev/null | sort -V | tail -n1 || true)"
fi

AAPT="${BT_DIR:+$BT_DIR/aapt}"
ZIPALIGN="${BT_DIR:+$BT_DIR/zipalign}"
APKSIGNER="${BT_DIR:+$BT_DIR/apksigner}"
[ -x "$AAPT" ] || AAPT="$(command -v aapt)"
[ -x "$ZIPALIGN" ] || ZIPALIGN="$(command -v zipalign)"
[ -x "$APKSIGNER" ] || APKSIGNER="$(command -v apksigner)"

echo "Using android.jar=$ANDROID_JAR"
echo "Using aapt=$AAPT"

build_one_overlay() {
  local name="$1"
  local src_dir="$ROOT_DIR/system_mods/overlay/$name"
  local wdir="$WORK_DIR/$name"
  mkdir -p "$wdir/src"
  cp -a "$src_dir/." "$wdir/src/"

  "$AAPT" package -f -M "$wdir/src/AndroidManifest.xml" \
    -S "$wdir/src/res" \
    -I "$ANDROID_JAR" \
    -F "$wdir/overlay_unaligned.apk"

  "$ZIPALIGN" -f 4 "$wdir/overlay_unaligned.apk" "$wdir/overlay_aligned.apk"

  "$APKSIGNER" sign --v1-signing-enabled true --v2-signing-enabled true \
    --ks "$KEYSTORE" --ks-pass pass:android --ks-key-alias androiddebugkey \
    --out "$OUT_DIR/${name}.apk" "$wdir/overlay_aligned.apk"
}

KEYSTORE="$WORK_DIR/testkey.jks"
keytool -genkeypair -noprompt \
  -keystore "$KEYSTORE" -storepass android -keypass android \
  -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 \
  -dname "CN=TR10RS1, OU=Android, O=Canaima, C=VE" >/dev/null 2>&1

build_one_overlay "TR10RS1GoFrameworkOverlay"
build_one_overlay "TR10RS1SystemUIOverlay"
build_one_overlay "TR10RS1SettingsOverlay"
build_one_overlay "TR10RS1LauncherOverlay"

ls -lh "$OUT_DIR/TR10RS1GoFrameworkOverlay.apk" "$OUT_DIR/TR10RS1SystemUIOverlay.apk" "$OUT_DIR/TR10RS1SettingsOverlay.apk" "$OUT_DIR/TR10RS1LauncherOverlay.apk"
echo "OVERLAY_BUILD_OK"
