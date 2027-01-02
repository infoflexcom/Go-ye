#!/usr/bin/env bash
# Android emulator smoke test for Go-Ye (Phase 1, task 1.7).
#
# Runs INSIDE reactivecircus/android-emulator-runner's `script:` block, where
# `adb` and the booted emulator are available. Run from apps/mobile_desktop.
#
# Writes build/screenshots/emulator-trace.txt so a later CI step can publish
# diagnostics as a check-run annotation (log archives are not always readable).
set -u

TRACE="build/screenshots/emulator-trace.txt"
SHOT="build/screenshots/android-splash.png"
APK="build/app/outputs/flutter-apk/app-debug.apk"
PKG="com.infoflex.goye"

mkdir -p build/screenshots
printf 'android emulator smoke test\n' > "$TRACE"

trace_run() {
  printf '\n--- %s\n' "$*" >> "$TRACE"
  "$@" >> "$TRACE" 2>&1
  printf 'rc=%s\n' "$?" >> "$TRACE"
}

trace_run command -v adb
trace_run adb wait-for-device
trace_run adb devices
trace_run ls -la build/app/outputs/flutter-apk/
trace_run adb install -r "$APK"
trace_run adb shell pm list packages "$PKG"
trace_run adb shell am start -n "$PKG/.MainActivity"

focused=0
i=0
while [ "$i" -lt 24 ]; do
  i=$((i + 1))
  sleep 5
  if adb shell dumpsys window 2>>"$TRACE" | grep -q "mCurrentFocus.*$PKG"; then
    focused=1
    printf 'focused after %ss\n' $((i * 5)) >> "$TRACE"
    break
  fi
done

adb shell dumpsys window 2>>"$TRACE" | grep -E "mCurrentFocus|mFocusedApp" >> "$TRACE" 2>&1
adb shell ps -A 2>>"$TRACE" | grep -i infoflex >> "$TRACE" 2>&1
adb logcat -d -b crash -t 40 >> "$TRACE" 2>&1
adb logcat -d -t 500 2>>"$TRACE" | grep -iE "flutter|infoflex|AndroidRuntime|E/" | tail -n 40 >> "$TRACE" 2>&1
mkdir -p build/screenshots
adb exec-out screencap -p > "$SHOT" 2>>"$TRACE"
size=$(stat -c%s "$SHOT" 2>/dev/null || echo 0)
printf 'screenshot bytes=%s\nfocused=%s\n' "$size" "$focused" >> "$TRACE"

cat "$TRACE"

if [ "$focused" -ne 1 ]; then
  echo "GOYE_EMU_FAIL: Go-Ye never became the focused window"
  exit 1
fi
if [ "$size" -lt 20000 ]; then
  echo "GOYE_EMU_FAIL: screenshot looks blank ($size bytes)"
  exit 1
fi
echo "GOYE_EMU_OK: Go-Ye launched, focused and rendered."
