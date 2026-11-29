#!/usr/bin/env bash
# Decompile an updated ytp.apk, remove the battery-optimization dialog check,
# rebuild and sign it with the saved project key.
#
# Usage: tools/ytp-debattery/build.sh <path-to-new-ytp.apk> [output.apk]
#
# Requires: apktool, a JDK (for keytool/apksigner), and Android build-tools
# (zipalign + apksigner). Installed previously via:
#   brew install apktool jadx
#   brew install --cask android-commandlinetools
#   sdkmanager --install "build-tools;35.0.0" --sdk_root=/opt/homebrew/share/android-commandlinetools

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KEYSTORE_DIR="$SCRIPT_DIR/keystore"
# shellcheck disable=SC1091
source "$KEYSTORE_DIR/keystore.env"

IN_APK="${1:?Usage: build.sh <path-to-new-ytp.apk> [output.apk]}"
OUT_APK="${2:-${IN_APK%.apk}-patched.apk}"

if [[ ! -f "$IN_APK" ]]; then
  echo "ERROR: input APK not found: $IN_APK" >&2
  exit 1
fi

export JAVA_HOME="${JAVA_HOME:-/opt/homebrew/opt/openjdk}"
export PATH="$JAVA_HOME/bin:$PATH"

# Pick the newest installed build-tools version automatically.
SDK_ROOT="${ANDROID_SDK_ROOT:-/opt/homebrew/share/android-commandlinetools}"
BT="$(find "$SDK_ROOT/build-tools" -maxdepth 1 -mindepth 1 -type d | sort -V | tail -1)"
if [[ -z "$BT" ]]; then
  echo "ERROR: no Android build-tools found under $SDK_ROOT/build-tools" >&2
  exit 1
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

echo "==> Decompiling $IN_APK"
apktool d -f "$IN_APK" -o "$WORK/decoded"

echo "==> Patching battery-optimization check"
python3 "$SCRIPT_DIR/patch_smali.py" "$WORK/decoded"

echo "==> Rebuilding"
apktool b "$WORK/decoded" -o "$WORK/unsigned.apk"

echo "==> Zipaligning"
"$BT/zipalign" -p 4 "$WORK/unsigned.apk" "$WORK/aligned.apk"

echo "==> Signing with $KEYSTORE_DIR/$KEYSTORE_FILE"
"$BT/apksigner" sign \
  --ks "$KEYSTORE_DIR/$KEYSTORE_FILE" \
  --ks-key-alias "$KEY_ALIAS" \
  --ks-pass "pass:$KEYSTORE_PASS" \
  --key-pass "pass:$KEY_PASS" \
  --out "$OUT_APK" \
  "$WORK/aligned.apk"

echo "==> Verifying signature"
"$BT/apksigner" verify "$OUT_APK"

echo "Done: $OUT_APK"
