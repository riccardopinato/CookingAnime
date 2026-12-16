#!/usr/bin/env bash
# Donor: CookingAnime #107 (89c0ffd). Debug x86-64, no commercial or Play path.
set -euo pipefail
cd "${GITHUB_WORKSPACE:?}"
OUT=build/emulator-acceptance
APK=build/app/outputs/flutter-apk/app-debug.apk
mkdir -p "$OUT"
test "$(git rev-parse HEAD)" = "${COOKING_SOURCE_SHA:?Exact PR/branch head required}"
test -s "$APK"
AAPT="$(find "$ANDROID_HOME/build-tools" -type f -name aapt | sort -V | tail -n 1)"
test -x "$AAPT"
BADGING="$("$AAPT" dump badging "$APK")"
PKG="$(sed -n "s/^package: name='\([^']*\)'.*/\1/p" <<< "$BADGING")"
test "$PKG" = com.riccardopinato.animekitchen
grep -q '^application-debuggable' <<< "$BADGING"
grep -q "^native-code:.*'x86_64'" <<< "$BADGING"
if grep -Eq "^uses-permission: name='(com.android.vending.BILLING|com.google.android.gms.permission.AD_ID)'" <<< "$BADGING"; then
  echo "EMULATOR_SCOPE_REJECTED: monetization permission; this lane is non-commercial"
  exit 1
fi

SERIAL="$(adb get-serialno)"
[[ "$SERIAL" == emulator-* ]]
[[ "$(adb -s "$SERIAL" shell getprop ro.boot.qemu | tr -d '\r')" = 1 || \
   "$(adb -s "$SERIAL" shell getprop ro.kernel.qemu | tr -d '\r')" = 1 ]]
# Only this disposable AVD is touched. Keep it disconnected while running
# the app so optional font loading cannot make a third-party request.
adb -s "$SERIAL" shell cmd connectivity airplane-mode enable
adb -s "$SERIAL" shell svc wifi disable
adb -s "$SERIAL" shell svc data disable
adb -s "$SERIAL" shell input keyevent KEYCODE_WAKEUP
adb -s "$SERIAL" shell wm dismiss-keyguard
offline=false
for attempt in {1..20}; do
  if [[ "$(adb -s "$SERIAL" shell settings get global airplane_mode_on | tr -d '\r')" = 1 ]] &&
     adb -s "$SERIAL" shell dumpsys connectivity | tr -d '\r' |
       grep -Ei '^[[:space:]]*Active default network: (none|null)[[:space:]]*$' > "$OUT/network.txt"; then
    offline=true
    break
  fi
  sleep 1
done
if [[ "$offline" != true ]]; then
  echo "EMULATOR_SCOPE_REJECTED: could not prove airplane mode with no default network"
  exit 1
fi

{
  printf 'network=airplane-mode/no-default-network\n'
  printf 'package=%s\nvariant=emulator-debug-x64-default-off\n' "$PKG"
  printf 'repository=%s\ncheckout=%s\ntree=%s\nrun=%s\nattempt=%s\n' \
    "$GITHUB_REPOSITORY" "$(git rev-parse HEAD)" "$(git rev-parse HEAD^{tree})" \
    "$GITHUB_RUN_ID" "$GITHUB_RUN_ATTEMPT"
  grep -E '^(package:|native-code:|application-debuggable)' <<< "$BADGING"
  sha256sum "$APK" .github/workflows/android-emulator-acceptance.yml
  stat -c 'apk_bytes=%s' "$APK"
  "$(dirname "$AAPT")/apksigner" verify --print-certs "$APK" | grep 'certificate SHA-256 digest:'
} | tee "$OUT/identity.txt"

# Keep real device logs on failure for distinguishing a platform splash,
# startup exceptions and unavailable accessibility; do not make them PASS.
if ! python3 tool/android_emulator_acceptance.py "$SERIAL" "$PKG" "$APK" "$OUT"; then
  adb -s "$SERIAL" logcat -d -t 500 \
    -s 'flutter:V' 'FlutterJNI:V' 'AndroidRuntime:V' 'ActivityTaskManager:I' '*:S' > "$OUT/logcat.txt" || true
  adb -s "$SERIAL" shell dumpsys window windows > "$OUT/windows.txt" || true
  exit 1
fi
