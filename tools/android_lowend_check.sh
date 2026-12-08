#!/usr/bin/env bash
# Phase 5.4 — the low-end usability pass, on a 2 GB emulator profile.
#
# Runs INSIDE reactivecircus/android-emulator-runner's `script:` block (adb is only
# on PATH there), from apps/mobile_desktop. The workflow boots API 30 with
# ram-size 2048 and 2 cores, so the app runs under the memory and CPU limits of the
# phone this pilot actually targets.
#
# The standard gate (tools/android_emu_login.sh) proves the app signs in. This one
# assumes that and asks the questions a 2 GB device raises:
#
#   1. Does it survive? A low-memory kill shows up as a process death or an
#      ActivityManager "Killing ... (adj" line, not as an exception.
#   2. Is any frame overflowing? A RenderFlex overflow paints a yellow-black bar in
#      the field and is only a log line here: "A RenderFlex overflowed by N pixels"
#      or "RIGHT OVERFLOWED BY".
#   3. Does the first frame arrive in a time a person would accept on this hardware?
#      Reported, not enforced: the emulator's host is fast, so a hard threshold here
#      would measure the runner. The number is printed so a regression can be
#      compared release to release.
#   4. Are the smallest-screen text sizes truncated? Every visible label is dumped
#      and checked for the ellipsis the layout adds when it cannot fit.
#
# Deliberately NOT asserting pixel timings: see docs/PILOT_PLAN.md for which
# measurements come from a device and which from this job.
set -u

TRACE="build/screenshots/lowend-trace.txt"
SHOT="build/screenshots/lowend-dashboard.png"
APK="build/app/outputs/flutter-apk/app-debug.apk"
PKG="com.infoflex.goye"
mkdir -p build/screenshots
printf 'android low-end usability pass\n' > "$TRACE"

# Outcomes are collected first and reported at the end. A single failure must not
# hide the other three (that is how the Flutter job once reported one exception for
# eight failing tests).
FAILURES=0
fail() {
  printf '\nFAIL: %s\n' "$*" >> "$TRACE"
  FAILURES=$((FAILURES + 1))
}
pass() { printf '\nok: %s\n' "$*" >> "$TRACE"; }

step() {
  printf '\n--- %s\n' "$*" >> "$TRACE"
  "$@" >> "$TRACE" 2>&1
  printf 'rc=%s\n' "$?" >> "$TRACE"
}

# ---------------------------------------------------------------- device facts
printf '\n--- device\n' >> "$TRACE"
{
  adb shell getprop ro.build.version.release
  adb shell getprop ro.build.version.sdk
  # MemTotal on a 2 GB profile is ~1.9 GB; a >3 GB number means the workflow
  # requested a profile it did not get, and the rest of this run proves nothing.
  adb shell cat /proc/meminfo | head -2
  adb shell cat /proc/cpuinfo | grep -c processor
} >> "$TRACE" 2>&1

MEM_TOTAL_KB=$(adb shell cat /proc/meminfo 2>/dev/null | awk '/MemTotal/ {print $2}' | tr -d '\r')
if [ -n "${MEM_TOTAL_KB:-}" ] && [ "$MEM_TOTAL_KB" -gt 3300000 ]; then
  fail "the emulator has $((MEM_TOTAL_KB / 1024)) MB of RAM, not a 2 GB profile — this run does not measure the target device"
fi

# Don't keep activities: recreate every screen from scratch, which is what a
# backgrounded app on a 2 GB phone lives with.
adb shell settings put global always_finish_activities 1 >> "$TRACE" 2>&1
# Remove the animation crutches so a janky build is not hidden behind a fade.
adb shell settings put global window_animation_scale 0 >> "$TRACE" 2>&1
adb shell settings put global transition_animation_scale 0 >> "$TRACE" 2>&1
adb shell settings put global animator_duration_scale 0 >> "$TRACE" 2>&1

# ---------------------------------------------------------------- fresh install
step adb uninstall "$PKG"
adb logcat -c >> "$TRACE" 2>&1
if ! adb install -r "$APK" >> "$TRACE" 2>&1; then
  fail "could not install $APK"
  printf '\n===== low-end trace =====\n'
  cat "$TRACE"
  exit 1
fi

# ---------------------------------------------------------------- cold start
# `am start -W` reports TotalTime, which is the cold-start number Android itself
# publishes — comparable with Play Console's "cold start" metric.
START_OUT=$(adb shell am start -W -n "$PKG/.MainActivity" 2>&1)
printf '%s\n' "$START_OUT" >> "$TRACE"
TOTAL_TIME=$(printf '%s' "$START_OUT" | awk '/TotalTime/ {print $2}' | tr -d '\r')
printf '\ncold start (am start -W TotalTime): %sms\n' "${TOTAL_TIME:-unknown}" >> "$TRACE"

# Wait for the first Flutter frame. The standard gate polls the accessibility tree;
# this reuses that idea without its login steps.
FRAME_OK=0
for _ in $(seq 1 60); do
  if adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 &&
     adb pull /sdcard/ui.xml build/screenshots/lowend-ui.xml >/dev/null 2>&1 &&
     grep -qiE 'Sign in|Dashboard|Go-Ye|Register' build/screenshots/lowend-ui.xml 2>/dev/null; then
    FRAME_OK=1
    break
  fi
  sleep 2
done
if [ "$FRAME_OK" -eq 1 ]; then
  pass "a first frame was painted and exposes content"
else
  fail "no frame with recognisable content appeared within 120 s"
fi

adb exec-out screencap -p > "$SHOT" 2>/dev/null || true
printf 'screenshot: %s (%s bytes)\n' "$SHOT" "$(wc -c < "$SHOT" 2>/dev/null || echo 0)" >> "$TRACE"

# ---------------------------------------------------------------- logcat checks
LOGCAT=build/screenshots/lowend-logcat.txt
adb logcat -d > "$LOGCAT" 2>&1 || true

# 1. Layout overflow. Flutter logs one line per overflowing RenderFlex; on a
#    narrow screen this is the most likely real defect and it is invisible unless
#    someone reads the log.
OVERFLOW=$(grep -ciE 'RenderFlex overflowed|OVERFLOWED BY' "$LOGCAT" 2>/dev/null || true)
if [ "${OVERFLOW:-0}" -gt 0 ]; then
  grep -iE -m 5 'RenderFlex overflowed|OVERFLOWED BY' "$LOGCAT" >> "$TRACE" 2>&1
  fail "$OVERFLOW layout overflow(s) logged — the app paints a truncated screen"
else
  pass "no layout overflow logged"
fi

# 2. Exceptions the app reported. A Dart exception is *not* fatal (the handler in
#    crash_reporting.dart keeps the app alive), which is exactly why it has to be
#    counted here: the app looking fine is not the app working.
DART_ERRORS=$(grep -cE '^(E/flutter|E/DartVM)' "$LOGCAT" 2>/dev/null || true)
if [ "${DART_ERRORS:-0}" -gt 0 ]; then
  grep -E -m 8 '^(E/flutter|E/DartVM)' "$LOGCAT" >> "$TRACE" 2>&1
  fail "$DART_ERRORS Dart error line(s) in logcat"
else
  pass "no Dart errors logged"
fi

# 3. Low-memory kills and OOM. This is the failure mode a 2 GB device has that a
#    large one never shows: the process disappears rather than crashing.
#
#    The patterns are deliberately narrow. An earlier version also matched a bare
#    `Killing <pid>:`, which ActivityManager logs for every routine app it stops —
#    including the app being replaced by the next install — so it reported OOM on a
#    healthy run. A check that cries wolf is worse than no check: it teaches the
#    reader to ignore the one line that matters.
#    `$PKG` is interpolated, so the pattern is built in double quotes.
OOM_PAT="lowmemorykiller|Out of memory|OutOfMemoryError|Killing [0-9]+: *${PKG//./\\.}(/| |$)|Killing [0-9]+:.*low memory"
if grep -qiE "$OOM_PAT" "$LOGCAT" 2>/dev/null; then
  grep -iE -m 5 "$OOM_PAT" "$LOGCAT" >> "$TRACE" 2>&1
  fail "the system killed the app or reported OOM — it does not fit in 2 GB"
else
  pass "no OOM or low-memory kill"
fi

# 4. Process still alive after all of that.
if adb shell pidof "$PKG" >/dev/null 2>&1; then
  pass "the app process is still running"
else
  fail "the app process is gone"
fi

# 5. Truncated labels. The accessibility dump carries every visible string; an
#    ellipsis means the layout cut it off. Reported with the strings so the fix is
#    obvious from the annotation.
if [ -f build/screenshots/lowend-ui.xml ]; then
  TRUNCATED=$(grep -o 'text="[^"]*…[^"]*"' build/screenshots/lowend-ui.xml 2>/dev/null | head -5 || true)
  if [ -n "${TRUNCATED:-}" ]; then
    printf '%s\n' "$TRUNCATED" >> "$TRACE"
    fail "a label is truncated on the small screen (see above)"
  else
    pass "no truncated labels visible"
  fi
fi

# ---------------------------------------------------------------- report
printf '\n===== low-end trace =====\n'
cat "$TRACE"

# One annotation per failure class, so a failure is readable without the log.
if [ "$FAILURES" -ne 0 ]; then
  BODY=$(grep -E '^FAIL:' "$TRACE" | tr '\n' '~' | cut -c1-5500)
  echo "::error title=Low-end usability ($FAILURES failures)::$BODY"
  exit 1
fi
echo "::notice title=Low-end usability::cold start ${TOTAL_TIME:-?}ms, no overflow, no OOM, no Dart errors"
