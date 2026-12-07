#!/usr/bin/env bash
# Phase 3.0 gate: prove the SAME test account signs in on the Android emulator.
#
# Runs INSIDE reactivecircus/android-emulator-runner's `script:` block (adb is
# only on PATH there), from apps/mobile_desktop. Assumes the API is reachable at
# 10.0.2.2:3099 (the emulator's alias for the host) and the seed has run.
#
# Drives the app with `adb shell input` and verifies success by reading the
# Flutter accessibility tree, then screenshots the signed-in dashboard.
set -u

TRACE="build/screenshots/login-trace.txt"
SHOT="build/screenshots/android-dashboard.png"
APK="build/app/outputs/flutter-apk/app-debug.apk"
PKG="com.infoflex.goye"
EMAIL="admin@goye.test"
PASSWORD="GoYeAdminPass2026"
mkdir -p build/screenshots
printf 'android login gate\n' > "$TRACE"

step() {
  printf '\n--- %s\n' "$*" >> "$TRACE"
  "$@" >> "$TRACE" 2>&1
  printf 'rc=%s\n' "$?" >> "$TRACE"
}

# Flutter renders to a single Android view, so input commands need a tap on a
# widget: dump the semantics tree, find the label, tap its centre.
tap_label() {
  local label="$1"
  adb shell uiautomator dump /sdcard/ui.xml >> "$TRACE" 2>&1
  adb pull /sdcard/ui.xml build/screenshots/ui.xml >> "$TRACE" 2>&1
  local bounds
  bounds=$(python3 - "$label" << 'PY'
import re, sys
label = sys.argv[1].lower()
text = open('build/screenshots/ui.xml', encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'<node[^>]*>', text):
    node = m.group(0)
    if label in node.lower():
        b = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', node)
        if b:
            x1, y1, x2, y2 = map(int, b.groups())
            print((x1 + x2) // 2, (y1 + y2) // 2)
            break
PY
)
  if [ -z "$bounds" ]; then
    printf 'label not found: %s\n' "$label" >> "$TRACE"
    return 1
  fi
  adb shell input tap $bounds >> "$TRACE" 2>&1
  sleep 1
}

type_text() { adb shell input text "$1" >> "$TRACE" 2>&1; sleep 1; }

step adb wait-for-device
step adb install -r "$APK"
step adb shell am start -n "$PKG/.MainActivity"
sleep 12

# Admin door -> email + password. The login screen is the first route when no
# session is stored, which is the case on a fresh install.
tap_label 'Admin' || true
sleep 2
tap_label 'Email' || true
type_text "$EMAIL"
tap_label 'Password' || true
type_text "$PASSWORD"
adb shell input keyevent 111 >> "$TRACE" 2>&1   # ESC closes the soft keyboard
sleep 1
tap_label 'Sign in' || true
sleep 10

adb shell uiautomator dump /sdcard/ui.xml >> "$TRACE" 2>&1
adb pull /sdcard/ui.xml build/screenshots/ui-after-login.xml >> "$TRACE" 2>&1
adb exec-out screencap -p > "$SHOT" 2>>"$TRACE"
size=$(stat -c%s "$SHOT" 2>/dev/null || echo 0)

if grep -qi 'dashboard' build/screenshots/ui-after-login.xml; then
  printf 'signed in: dashboard visible\n' >> "$TRACE"
  ok=1
else
  printf 'signed in: dashboard NOT visible\n' >> "$TRACE"
  ok=0
fi
printf 'screenshot bytes=%s\n' "$size" >> "$TRACE"
cat "$TRACE"

if [ "$ok" -ne 1 ]; then
  echo "GOYE_ANDROID_LOGIN_FAIL: the dashboard was never reached"
  exit 1
fi
if [ "$size" -lt 20000 ]; then
  echo "GOYE_ANDROID_LOGIN_FAIL: screenshot too small ($size bytes)"
  exit 1
fi
