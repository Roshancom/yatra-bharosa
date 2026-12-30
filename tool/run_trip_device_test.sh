#!/usr/bin/env bash
# Runs integration_test/trip_tracking_device_test.dart on a connected Android
# emulator, simulating a drive with `adb emu geo fix` (one fix every 2 s,
# ~15 m apart). Usage: tool/run_trip_device_test.sh [device-id]
#
# The start point is a test value only (passed as GPS input, never used by
# app code). Override with START_LAT / START_LNG.
set -euo pipefail
cd "$(dirname "$0")/.."

ADB="${ADB:-$HOME/Android/Sdk/platform-tools/adb}"
DEVICE="${1:-emulator-5554}"
PKG=com.yatrabharosa.yatra_bharosa
LAT="${START_LAT:-27.7000}"
LNG="${START_LNG:-85.3000}"
LOG="$(mktemp)"

# Build the test app first (nothing builds while the emulator is busy), then
# install it and grant runtime permissions so no system dialog blocks the run.
APK=build/app/outputs/flutter-apk/app-debug.apk
if [[ "${SKIP_BUILD:-0}" != 1 ]]; then
  flutter build apk --debug -t integration_test/trip_tracking_device_test.dart \
    --dart-define-from-file=env/dev.json >/dev/null
fi
"$ADB" -s "$DEVICE" install -r "$APK" >/dev/null
for p in ACCESS_FINE_LOCATION ACCESS_COARSE_LOCATION POST_NOTIFICATIONS; do
  "$ADB" -s "$DEVICE" shell pm grant "$PKG" "android.permission.$p" || true
done
"$ADB" -s "$DEVICE" shell settings put secure location_mode 3 || true
"$ADB" -s "$DEVICE" logcat -c

feed() {
  local i=0
  while true; do
    # ~15 m north per step (0.000135° latitude), longitude first for geo fix.
    local lat; lat=$(awk -v a="$LAT" -v i="$i" 'BEGIN{printf "%.6f", a + i*0.000135}')
    "$ADB" -s "$DEVICE" emu geo fix "$LNG" "$lat" >/dev/null 2>&1 || true
    i=$((i + 1))
    sleep 2
  done
}

background_phase() {
  # When the test says so, press Home, wait, then reopen the app.
  "$ADB" -s "$DEVICE" logcat -v raw -s flutter:I | while read -r line; do
    echo "$line" >> "$LOG"
    if [[ "$line" == *"YB_IT: background-now"* ]]; then
      "$ADB" -s "$DEVICE" shell input keyevent KEYCODE_HOME
      sleep 1
      "$ADB" -s "$DEVICE" shell dumpsys activity services "$PKG" \
        | grep -E "ForegroundService|isForeground" | head -3 | sed 's/^/[service while in background] /'
      sleep 24
      "$ADB" -s "$DEVICE" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
    fi
  done
}

feed & FEED=$!
background_phase & BG=$!
trap 'kill $FEED $BG 2>/dev/null || true' EXIT

flutter drive -d "$DEVICE" --driver=test_driver/integration_test.dart \
  --target=integration_test/trip_tracking_device_test.dart \
  --use-application-binary="$APK" --keep-app-running
echo "--- markers ---"
grep "YB_IT" "$LOG" || true
