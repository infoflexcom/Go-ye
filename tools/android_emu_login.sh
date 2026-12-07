#!/usr/bin/env bash
# Phase 3.0 gate: prove the SAME test account signs in on the Android emulator.
#
# Runs INSIDE reactivecircus/android-emulator-runner's `script:` block (adb is
# only on PATH there), from apps/mobile_desktop. Assumes the API is reachable at
# 10.0.2.2:3099 (the emulator's alias for the host) and the seed has run.
#
# Drives the app with `adb shell input` and verifies success by reading the
# Flutter accessibility tree, then screenshots the signed-in dashboard.
#
# Every step POLLS for the label it needs instead of sleeping a fixed time: the
# first emulator run failed because the tree took longer to expose the login
# screen than the script's 12 s sleep, so "Admin" was never on screen when the
# tap fired and the whole sequence typed into nothing.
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

# Pull the current accessibility tree into build/screenshots/ui.xml.
dump_tree() {
  adb shell uiautomator dump /sdcard/ui.xml >> "$TRACE" 2>&1
  adb pull /sdcard/ui.xml build/screenshots/ui.xml >> "$TRACE" 2>&1
}

# Bounds (x y) of the first node whose dump mentions $1, case-insensitively.
# Empty when the label is not on screen.
label_bounds() {
  python3 - "$1" << 'PY'
import re, sys
label = sys.argv[1].lower()
try:
    text = open('build/screenshots/ui.xml', encoding='utf-8', errors='ignore').read()
except OSError:
    sys.exit(0)
for m in re.finditer(r'<node[^>]*>', text):
    node = m.group(0)
    if label in node.lower():
        b = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', node)
        if b:
            x1, y1, x2, y2 = map(int, b.groups())
            print((x1 + x2) // 2, (y1 + y2) // 2)
            break
PY
}

# wait_label <label> <timeout-seconds>: 0 when the label appears.
wait_label() {
  local label="$1" timeout="${2:-60}" waited=0 bounds
  while [ "$waited" -lt "$timeout" ]; do
    dump_tree
    bounds=$(label_bounds "$label")
    if [ -n "$bounds" ]; then
      printf 'found %s at %s after %ss\n' "$label" "$bounds" "$waited" >> "$TRACE"
      return 0
    fi
    sleep 3
    waited=$((waited + 3))
  done
  printf 'label never appeared: %s (%ss)\n' "$label" "$timeout" >> "$TRACE"
  return 1
}

tap_label() {
  local label="$1" bounds
  wait_label "$label" "${2:-60}" || return 1
  bounds=$(label_bounds "$label")
  [ -z "$bounds" ] && return 1
  adb shell input tap $bounds >> "$TRACE" 2>&1
  sleep 1
}

type_text() { adb shell input text "$1" >> "$TRACE" 2>&1; sleep 1; }

step adb wait-for-device
step adb install -r "$APK"
step adb shell am start -n "$PKG/.MainActivity"

# A widget UI exposes one Android node, so a label match needs the accessibility
# tree to be populated. Log what the app itself said while it started: a crash
# and a slow first frame are otherwise indistinguishable from "no label".
printf '\n--- logcat (app)\n' >> "$TRACE"
adb logcat -d -s flutter:V ActivityManager:I AndroidRuntime:E >> "$TRACE" 2>&1
adb shell dumpsys window windows | grep -E 'mCurrentFocus|mFocusedApp' >> "$TRACE" 2>&1

# The login screen is the first route when no session is stored, which is the
# case on a fresh install. Give the first frame up to 90 s: a cold debug build on
# a KVM-less fallback emulator is slow.
if ! wait_label 'Phone OTP' 90 && ! wait_label 'Admin' 30; then
  adb exec-out screencap -p > "build/screenshots/android-login-missing.png" 2>>"$TRACE"
  adb logcat -d >> "build/screenshots/logcat.txt" 2>&1
  printf 'the login screen never rendered\n' >> "$TRACE"
  # Publish what the device said, not just that nothing was found.
  why=$( (grep -iE 'fatal|exception|error|flutter' build/screenshots/logcat.txt | tail -n 15) 2>/dev/null | tr '\n' '~' | cut -c1-1500)
  echo "::error title=Android login gate::$(printf '%s' "$why" | tr '\n' ' ')"
  grep -iE 'fatal|exception|error' build/screenshots/logcat.txt | tail -n 20
  exit 1
fi

# Admin door -> email + password.
if tap_label 'Admin' 60; then
  wait_label 'Email' 30 || true
  tap_label 'Email' 30 || true
  type_text "$EMAIL"
  tap_label 'Password' 30 || true
  type_text "$PASSWORD"
  adb shell input keyevent 111 >> "$TRACE" 2>&1   # ESC closes the soft keyboard
  sleep 1
  tap_label 'Sign in' 30 || true
fi

# The dashboard proves the whole path: login -> token -> /dashboards/me.
signed_in=0
waited=0
while [ "$waited" -lt 45 ]; do
  dump_tree
  if grep -qi 'dashboard' build/screenshots/ui.xml; then
    signed_in=1
    break
  fi
  sleep 3
  waited=$((waited + 3))
done

adb pull /sdcard/ui.xml build/screenshots/ui-after-login.xml >> "$TRACE" 2>&1
adb exec-out screencap -p > "$SHOT" 2>>"$TRACE"
size=$(stat -c%s "$SHOT" 2>/dev/null || echo 0)

if [ "$signed_in" -eq 1 ]; then
  printf 'signed in: dashboard visible\n' >> "$TRACE"
else
  printf 'signed in: dashboard NOT visible after %ss\n' "$waited" >> "$TRACE"
fi
printf 'screenshot bytes=%s\n' "$size" >> "$TRACE"
cat "$TRACE"

if [ "$signed_in" -ne 1 ]; then
  echo "GOYE_ANDROID_LOGIN_FAIL: the dashboard was never reached"
  exit 1
fi
if [ "$size" -lt 20000 ]; then
  echo "GOYE_ANDROID_LOGIN_FAIL: screenshot too small ($size bytes)"
  exit 1
fi
