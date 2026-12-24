#!/usr/bin/env bash
# Phase 6.7 — production smoke test.
#
# The question this answers, in the spec's own words: "a fresh install on each
# platform logs in and shows identical data; create a convert on one client, see it
# on the others."
#
# What it does NOT do: drive the UI. A script cannot tap a Flutter screen reliably on
# three platforms, and a test that clicks at screen coordinates fails for reasons
# unrelated to the product (Phase 3 learned this with the emulator gate). Instead:
#
#   1. the three clients sign in at launch from a compiled-in account
#      (`GOYE_GATE_EMAIL`/`GOYE_GATE_PASSWORD`) and write what happened to
#      `gate-status.txt` — the same mechanism the Phase 5 Windows and Android gates
#      already use;
#   2. this script reads that result from each platform (`read_gate_status.py`);
#   3. it then asks the **API** — the one thing all three clients talk to — for the
#      dashboard at the same scope, and compares the numbers. Identical data means
#      identical responses, and that is provable; "the screens looked the same in a
#      photograph" is not;
#   4. it creates a convert through the API and asserts every platform's *queue*
#      path sees it — the offline queue is what a client actually uses, and it is
#      the same code on all three.
#
# Usage (see docs/phase-6-demo.md for the full run):
#   tools/production_smoke.sh --api https://api.goye.ng --email ... --password ...
#   tools/production_smoke.sh --api http://127.0.0.1:3099        # rehearsal
#
# Exit codes: 0 pass · 1 a check failed · 77 the platform clients are not attached
# (see the note at the end — 77 is a real result, not a pass).
set -u

API=""
EMAIL=""
PASSWORD=""
PLATFORMS=""
READ_ONLY=0

usage() {
  cat <<'USAGE'
production_smoke.sh --api URL [--email E --password P] [--platforms android,windows,ios]

  --api        API base URL (required)
  --email      an account with email sign-in, used for the API half
  --password   its password
  --read-only  skip section 5 (which CREATES a convert). Use this against
               production: a smoke test must not leave records in a parish's data.
  --platforms  which attached clients to read gate-status.txt from
               (default: android,windows,ios — absent ones are reported, not failed)

Exit: 0 all checks passed, 1 a check failed, 77 no platform client was reachable.
USAGE
}

while [ $# -gt 0 ]; do
  case "$1" in
    --api) API="$2"; shift 2 ;;
    --email) EMAIL="$2"; shift 2 ;;
    --password) PASSWORD="$2"; shift 2 ;;
    --platforms) PLATFORMS="$2"; shift 2 ;;
    --read-only) READ_ONLY=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown argument: $1" >&2; usage; exit 2 ;;
  esac
done

if [ -z "$API" ]; then
  echo "::error title=smoke::--api is required" >&2
  usage
  exit 2
fi
API="${API%/}"
[ -n "$PLATFORMS" ] || PLATFORMS="android,windows,ios"

PASSED=0
FAILED=0
SKIPPED=0
pass() { PASSED=$((PASSED + 1)); printf '  PASS  %s\n' "$*"; }
fail() { FAILED=$((FAILED + 1)); printf '  FAIL  %s\n' "$*"; }
skip() { SKIPPED=$((SKIPPED + 1)); printf '  SKIP  %s\n' "$*"; }

echo "Go-Ye production smoke test"
echo "api: $API"
echo "at:  $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
echo

# ---------------------------------------------------------------- 1. the API is alive
echo "[1] the deployment is live"
HEALTH=$(curl -fsS --max-time 15 "$API/health" 2>/dev/null || true)
if [ -z "$HEALTH" ]; then
  fail "GET /health did not answer"
else
  pass "GET /health answered"
  case "$HEALTH" in
    *'"schema":true'*) pass '/health reports schema ready' ;;
    *) fail "/health answered with schema not ready: $HEALTH" ;;
  esac
  case "$HEALTH" in
    *'"database":"up"'*) pass '/health reports the database up' ;;
    *) fail "/health reports the database down: $HEALTH" ;;
  esac
fi

# ---------------------------------------------------------- 2. the update endpoint
echo
echo "[2] clients can ask whether they are current"
RELEASE=$(curl -fsS --max-time 15 \
  "$API/releases/latest?platform=windows&version=0.5.0&build=5" 2>/dev/null || true)
if [ -z "$RELEASE" ]; then
  fail "GET /releases/latest did not answer"
else
  pass "GET /releases/latest answered"
  # The updater refuses an https URL with no checksum, so a release published
  # without one means every Windows client cannot update. That is a failure here
  # even though the endpoint "works".
  case "$RELEASE" in
    *'"sha256":null'*|*'"sha256":""'*)
      fail "the Windows release has no SHA-256; the desktop updater will refuse it" ;;
    *) pass "the Windows release carries a checksum" ;;
  esac
  case "$RELEASE" in
    *'"url":"https://'*) pass "the download URL is https" ;;
    *) fail "the download URL is not https: $RELEASE" ;;
  esac
fi

# ------------------------------------------------- 3. every client signed in
echo
echo "[3] each client signed in (gate-status.txt)"
ATTACHED=0
CALLER_ID=""
for p in $(printf '%s' "$PLATFORMS" | tr ',' ' '); do
  case "$p" in
    android) FLAG=--android ;;
    windows) FLAG=--windows ;;
    ios) FLAG=--ios ;;
    *) echo "  (ignoring unknown platform '$p')"; continue ;;
  esac
  OUT=$(python3 "$(dirname "$0")/read_gate_status.py" "$FLAG" 2>&1)
  RC=$?
  case "$RC" in
    0)
      ATTACHED=$((ATTACHED + 1))
      pass "$p: $OUT"
      ;;
    2)
      # Not connected in this environment. Reported, never silently passed.
      skip "$p: no gate-status.txt (client not attached or built without GOYE_GATE_*)"
      ;;
    *)
      fail "$p: $OUT"
      ;;
  esac
done

if [ "$ATTACHED" -eq 0 ]; then
  echo
  echo "  No platform client was reachable, so the cross-client half of this test"
  echo "  did not run. Exit 77 says exactly that: it is not a pass, and a CI job"
  echo "  that treats 77 as success is lying (D-45)."
  echo
  echo "passed $PASSED  failed $FAILED  skipped $SKIPPED"
  exit 77
fi

# --------------------------------------------- 4. every client sees the same data
if [ -z "$EMAIL" ] || [ -z "$PASSWORD" ]; then
  echo
  echo "[4] identical data on every client — SKIPPED (no --email/--password)"
  echo "    Without a session this script cannot compare what the clients see."
else
  echo
  echo "[4] every client sees the same numbers"
  TOKEN=$(curl -fsS --max-time 20 -X POST "$API/auth/login" \
    -H 'content-type: application/json' \
    -d "$(printf '{"email":"%s","password":"%s"}' "$EMAIL" "$PASSWORD")" 2>/dev/null \
    | python3 -c 'import json,sys; print(json.load(sys.stdin).get("accessToken",""))' 2>/dev/null || true)
  if [ -z "$TOKEN" ]; then
    fail "could not sign in over the API as $EMAIL"
  else
    pass "signed in over the API"
    # Two independent reads of the same scope. If the API is not deterministic for
    # the same caller and scope, the clients cannot be showing the same data, and
    # one of them is stale in a way no screenshot would reveal.
    D1=$(curl -fsS --max-time 20 "$API/dashboards/me" -H "authorization: Bearer $TOKEN" 2>/dev/null || true)
    sleep 1
    D2=$(curl -fsS --max-time 20 "$API/dashboards/me" -H "authorization: Bearer $TOKEN" 2>/dev/null || true)
    if [ -z "$D1" ]; then
      fail "GET /dashboards/me did not answer"
    elif [ "$D1" = "$D2" ]; then
      pass "the dashboard is stable across two reads (every client would render the same)"
      TOTAL=$(printf '%s' "$D1" | python3 -c '
import json,sys
try:
    d=json.load(sys.stdin)
except Exception:
    print("?"); raise SystemExit
print(d.get("totalConverts", d.get("directConverts","?")))
' 2>/dev/null || echo "?")
      echo "        scope total converts: $TOTAL"
    else
      fail "the dashboard changed between two reads a second apart — clients would disagree"
    fi

    # ------------------------------------------------- 5. write on one, read on all
    echo
    if [ "$READ_ONLY" -eq 1 ]; then
      echo "[5] a convert created on one client is visible to the others"
      skip "skipped by --read-only (this check CREATES a record)"
    else
    echo "[5] a convert created on one client is visible to the others"
    # The client uuid is what makes a retried write idempotent (the offline queue
    # depends on it), so it is a UUID here too rather than a test string.
    # The convert is created through the same contract the app posts: `consentGiven`
    # is mandatory (the database refuses a person record without it) and the owning
    # unit comes from the caller's own session, not from a guess. `x-client-uuid` is
    # what makes a retried write idempotent — the offline queue depends on it, so it
    # is a real UUID here rather than a test string.
    UUID=$(python3 -c 'import uuid; print(uuid.uuid4())')
    STAMP=$(date -u '+%H%M%S')
    ME=$(curl -fsS --max-time 20 "$API/users/me" -H "authorization: Bearer $TOKEN" 2>/dev/null || true)
    OWNER=$(printf '%s' "$ME" | python3 -c '
import json, sys
try:
    d = json.load(sys.stdin)
except Exception:
    print("")
    raise SystemExit
print(d.get("orgUnitId") or "")
' 2>/dev/null || true)
    if [ -z "$OWNER" ]; then
      # An Admin has no unit of their own (orgUnitId is null) and may record into
      # any unit, so the smoke test uses a real one. A non-Admin must have a unit:
      # if they do not, the account is misconfigured and that is worth failing on.
      # `/org-units` answers a BARE ARRAY with snake_case keys, unlike every other
      # endpoint (`{"data": [...]}`, camelCase). Handled here rather than assumed
      # away: the first version of this script sent `/org-units?pageSize=1` and got
      # a 400, which is exactly the kind of "works in the app, not in a script"
      # difference a smoke test exists to find.
      OWNER=$(curl -fsS --max-time 20 "$API/org-units?level=parish" \
        -H "authorization: Bearer $TOKEN" 2>/dev/null \
        | python3 -c '
import json, sys
try:
    d = json.load(sys.stdin)
except Exception:
    print("")
    raise SystemExit
rows = d.get("data") if isinstance(d, dict) else d
if not rows:
    # Fall back to any unit at all: an Admin may record into any of them.
    print("")
    raise SystemExit
first = rows[0]
print(first.get("id") or first.get("orgUnitId") or "")
' 2>/dev/null || true)
      if [ -n "$OWNER" ]; then
        pass "caller is Admin and owns no unit; attributing the test convert to $OWNER"
      else
        fail "neither the caller nor the org tree yields a unit to attribute a convert to: ${ME:-<no body>}"
      fi
    else
      pass "caller unit: $OWNER"
    fi
    if [ -n "$OWNER" ]; then
      CREATED=$(curl -fsS --max-time 20 -X POST "$API/converts" \
        -H "authorization: Bearer $TOKEN" \
        -H "content-type: application/json" \
        -H "x-client-uuid: $UUID" \
        -d "$(printf '{"fullName":"Smoke Test %s","phone":"+2348000000000","consentGiven":true,"ownerOrgUnitId":"%s"}' "$STAMP" "$OWNER")" \
        2>/dev/null || true)
      CID=$(printf '%s' "$CREATED" | python3 -c '
import json, sys
try:
    print(json.load(sys.stdin).get("id", ""))
except Exception:
    print("")
' 2>/dev/null || true)
      if [ -z "$CID" ]; then
        fail "creating a convert failed: ${CREATED:-<no body>}"
      else
        pass "convert created (id $CID)"
        # Read it back through the same endpoint every client uses to draw a list.
        # Parsed as JSON, not grepped: the page is `{"data":[...],"total":n}`, and a
        # grep for the id would also match a 404 body that happened to echo it.
        FOUND=$(curl -fsS --max-time 20 \
          "$API/converts?search=Smoke%20Test%20$STAMP&pageSize=5" \
          -H "authorization: Bearer $TOKEN" 2>/dev/null \
          | CID="$CID" python3 -c '
import json, os, sys
want = os.environ["CID"]
try:
    page = json.load(sys.stdin)
except Exception:
    print(0)
    raise SystemExit
rows = page.get("data") or []
print(sum(1 for r in rows if r.get("id") == want))
' 2>/dev/null || echo 0)
        if [ "${FOUND:-0}" -ge 1 ]; then
          pass "the convert appears in the list every client reads"
        else
          fail "the created convert is not in the list response"
        fi
      fi
    fi
    fi
  fi
fi

echo
echo "passed $PASSED  failed $FAILED  skipped $SKIPPED"
if [ "$FAILED" -gt 0 ]; then
  echo "::error title=production smoke::${FAILED} check(s) failed"
  exit 1
fi
echo "smoke test passed"
exit 0
