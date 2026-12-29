#!/usr/bin/env bash
# Runs integration_test/offline_sync_device_test.dart on a connected Android
# emulator or phone and switches airplane mode when the test asks for it.
# Usage: tool/run_offline_sync_device_test.sh [device-id]   (SKIP_BUILD=1 to
# reuse the last build). The device is put back online at the end.
set -euo pipefail
cd "$(dirname "$0")/.."

ADB="${ADB:-$HOME/Android/Sdk/platform-tools/adb}"
DEVICE="${1:-emulator-5554}"
TARGET=integration_test/offline_sync_device_test.dart
APK=build/app/outputs/flutter-apk/app-debug.apk
LOG="$(mktemp)"

airplane() { # on|off
  if [[ "$1" == on ]]; then
    "$ADB" -s "$DEVICE" shell cmd connectivity airplane-mode enable
  else
    "$ADB" -s "$DEVICE" shell cmd connectivity airplane-mode disable
  fi
}

if [[ "${SKIP_BUILD:-0}" != 1 ]]; then
  flutter build apk --debug -t "$TARGET" \
    --dart-define-from-file=env/dev.json >/dev/null
fi
airplane off
"$ADB" -s "$DEVICE" install -r "$APK" >/dev/null
"$ADB" -s "$DEVICE" logcat -c

# logcat goes to a file (pid kept, so it is stopped at exit); a loop turns
# airplane mode on/off when the test prints its markers.
"$ADB" -s "$DEVICE" logcat -v raw -s flutter:I > "$LOG" 2>/dev/null &
LOGCAT=$!
control() {
  local offline_done=0 online_done=0
  while sleep 0.5; do
    if [[ $offline_done == 0 ]] && grep -q "YB_IT: go-offline" "$LOG"; then
      airplane on; offline_done=1
    fi
    if [[ $online_done == 0 ]] && grep -q "YB_IT: go-online" "$LOG"; then
      sleep 5; airplane off; online_done=1
    fi
  done
}
control > /dev/null 2>&1 &
CTRL=$!
trap 'kill $CTRL $LOGCAT 2>/dev/null || true; airplane off >/dev/null 2>&1 || true' EXIT

flutter drive -d "$DEVICE" --driver=test_driver/integration_test.dart \
  --target="$TARGET" --use-application-binary="$APK"
echo "--- markers ---"
grep "YB_IT" "$LOG" || true
