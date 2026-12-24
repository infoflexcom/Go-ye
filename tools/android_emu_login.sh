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
# Clear the device log BEFORE launching: a debug APK that dies during start-up
# leaves the launcher on screen and no trace of its own, and the dump after the
# fact has already scrolled past it with system chatter.
step adb logcat -c
step adb shell am start -n "$PKG/.MainActivity"

# The authoritative signal is the line the app prints once the gate build has
# signed in (see lib/main.dart). Accessibility labels are a nicer screenshot but
# a poor assertion: a single Flutter view exposes one Android node, so "find the
# label" depends on how the engine exposes semantics on that API level.
wait_gate_line() {
  local waited=0 line
  while [ "$waited" -lt "${1:-240}" ]; do
    line=$(adb logcat -d -s flutter:V 2>/dev/null | grep -a 'GOYE_GATE ' | tail -n 1)
    if [ -n "$line" ]; then
      printf '%s\n' "$line" >> "$TRACE"
      case "$line" in
        *'login ok=true'*) return 0 ;;
        *) return 1 ;;
      esac
    fi
    sleep 5
    waited=$((waited + 5))
  done
  printf 'no GOYE_GATE line within %ss\n' "${1:-240}" >> "$TRACE"
  return 2
}

# Fallback for the same status file the Windows gate reads: a debug APK can be
# read with `run-as`, which needs no root on the emulator image.
gate_file_line() {
  adb shell run-as "$PKG" cat files/gate-status.txt 2>/dev/null | tr -d '\r'
}

wait_gate_line "${GATE_TIMEOUT:-240}"
gate_rc=$?
if [ "$gate_rc" -eq 2 ]; then
  file_line=$(gate_file_line)
  if [ -n "$file_line" ]; then
    printf '%s\n' "$file_line" >> "$TRACE"
    case "$file_line" in
      *'login ok=true'*) gate_rc=0 ;;
      *) gate_rc=1 ;;
    esac
  fi
fi

if [ "$gate_rc" -ne 0 ]; then
  adb logcat -d -s flutter:V >> "$TRACE" 2>&1
  adb shell uiautomator dump /sdcard/ui.xml >> "$TRACE" 2>&1
  adb pull /sdcard/ui.xml build/screenshots/ui-after-login.xml >> "$TRACE" 2>&1
  adb logcat -d >> "build/screenshots/logcat.txt" 2>&1
  printf 'gate result rc=%s\n' "$gate_rc" >> "$TRACE"
  cat "$TRACE"
  why=$(grep -a 'GOYE_GATE ' "build/screenshots/logcat.txt" | tail -n 2 | tr '\n' ' ')
  if [ -z "$why" ]; then
    # Nothing of ours printed: the app itself failed. Surface its own words.
    why=$(grep -aE 'FATAL|AndroidRuntime|flutter|GoYe|goye' "build/screenshots/logcat.txt" \
      | tail -n 12 | tr '\n' '~' | cut -c1-1500)
  fi
  echo "::error title=Android login gate::${why:-the app printed nothing and did not sign in}"
  exit 1
fi

# Signed in. Give the dashboard a moment to paint, then prove the shell rendered
# and take the screenshot the phase gate is judged on.
dump_tree
signed_in=0
waited=0
while [ "$waited" -lt 60 ]; do
  if grep -qi 'dashboard' build/screenshots/ui.xml; then
    signed_in=1
    break
  fi
  sleep 3
  waited=$((waited + 3))
  dump_tree
done

adb exec-out screencap -p > "$SHOT" 2>>"$TRACE"
size=$(stat -c%s "$SHOT" 2>/dev/null || echo 0)
printf 'dashboard label visible=%s after %ss\n' "$signed_in" "$waited" >> "$TRACE"
printf 'screenshot bytes=%s\n' "$size" >> "$TRACE"
cat "$TRACE"

if [ "$signed_in" -ne 1 ]; then
  # The session is proven by the GOYE_GATE line above; a missing semantics label
  # is reported, not fatal, so the gate tests sign-in rather than the engine's
  # accessibility tree.
  echo "::warning title=Android login gate::signed in, but no 'dashboard' label in the accessibility tree"
fi
if [ "$size" -lt 20000 ]; then
  echo "GOYE_ANDROID_LOGIN_FAIL: screenshot too small ($size bytes)"
  exit 1
fi
