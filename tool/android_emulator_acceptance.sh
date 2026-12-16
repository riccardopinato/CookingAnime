#!/usr/bin/env bash
# The existing emulator workflow builds one default-off debug APK, not the
# combined monetization ARM64 candidate or Play bundle.
set -euo pipefail
cd "$GITHUB_WORKSPACE"
OUT=build/emulator-acceptance
APK=build/app/outputs/flutter-apk/app-debug.apk
mkdir -p "$OUT"
test -s "$APK"
AAPT="$(find "$ANDROID_HOME/build-tools" -type f -name aapt | sort -V | tail -n 1)"
test -x "$AAPT"
BADGING="$("$AAPT" dump badging "$APK")"
PKG="$(sed -n "s/^package: name='\([^']*\)'.*/\1/p" <<< "$BADGING")"
test "$PKG" = com.riccardopinato.animekitchen
grep -q '^application-debuggable' <<< "$BADGING"
SERIAL="$(adb get-serialno)"
[[ "$SERIAL" == emulator-* ]]
[[ "$(adb -s "$SERIAL" shell getprop ro.boot.qemu | tr -d '\r')" = 1 || \
   "$(adb -s "$SERIAL" shell getprop ro.kernel.qemu | tr -d '\r')" = 1 ]]
{
  printf 'package=%s\nvariant=emulator-debug-x64-default-off\n' "$PKG"
  printf 'repository=%s\ncheckout=%s\ntree=%s\nrun=%s\nattempt=%s\n' \
    "$GITHUB_REPOSITORY" "$(git rev-parse HEAD)" "$(git rev-parse HEAD^{tree})" \
    "$GITHUB_RUN_ID" "$GITHUB_RUN_ATTEMPT"
  grep -E '^(package:|native-code:|application-debuggable)' <<< "$BADGING"
  sha256sum "$APK" .github/workflows/android-emulator-acceptance.yml
  stat -c 'apk_bytes=%s' "$APK"
  "$(dirname "$AAPT")/apksigner" verify --print-certs "$APK" | grep 'certificate SHA-256 digest:'
} | tee "$OUT/identity.txt"

python3 tool/android_emulator_acceptance.py "$SERIAL" "$PKG" "$APK" "$OUT"
