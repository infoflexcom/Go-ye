#!/usr/bin/env bash
#
# One command that produces a load-test result you can quote.
#
#   ./tools/load-test.sh 100          # the 100-user profile
#   ./tools/load-test.sh 1000         # the 1,000-user profile
#   ./tools/load-test.sh 10000        # the spec's 10,000-user profile
#
# Or point it at an already-deployed instance, where the whole point is that you do
# not start anything locally:
#
#   GOYE_TARGET=https://api.staging.goye.ng ./tools/load-test.sh 10000
#
# What it does, in order, and why each step exists:
#
#   1. Refuse to run without a database if it has to start one — a load test against
#      an empty database measures the empty database.
#   2. Seed at scale (`db:seed:scale`, 1M converts / 500k members) unless told the
#      target is already sized. The row counts *are* the workload.
#   3. Start the API, and wait for `/health` rather than sleeping.
#   4. Warm up, then run the harness for the named profile.
#   5. Print the result and the machine it ran on, so the number has a context.
#   6. Stop the API it started. Never leave a listener behind.
#
# It deliberately does NOT write docs/LOAD_TEST_RESULTS.md. A script that edits the
# honest record can edit it dishonestly; a human copies the table across and adds the
# date. The raw output is kept under /tmp and its path is printed.
set -euo pipefail

PROFILE="${1:-100}"
shift || true

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
API_DIR="$ROOT/apps/api"

case "$PROFILE" in
  100|1000|10000) ;;
  *)
    echo "profile must be 100, 1000 or 10000 — got '$PROFILE'" >&2
    echo "the brief specifies 10,000; the smaller two exist so a laptop can say" >&2
    echo "honestly which one it ran" >&2
    exit 2
    ;;
esac

# A deployed target is a different job: no local seeding, no local API, and the
# numbers mean something the local ones cannot.
EXTERNAL_TARGET="${GOYE_TARGET:-}"
BASE_URL="${EXTERNAL_TARGET:-http://127.0.0.1:3000}"
DB_URL="${DATABASE_URL:-postgresql://postgres:postgres@127.0.0.1:5433/goye}"
ADMIN_URL="${DATABASE_ADMIN_URL:-$DB_URL}"
JWT="${JWT_SECRET:-ci-jwt-secret}"
OUT="/tmp/goye-load-$PROFILE-$(date -u +%Y%m%dT%H%M%SZ).log"

API_PID=""

cleanup() {
  if [ -n "$API_PID" ] && kill -0 "$API_PID" 2>/dev/null; then
    kill "$API_PID" 2>/dev/null || true
    wait "$API_PID" 2>/dev/null || true
    echo "stopped the API it started (pid $API_PID)"
  fi
}
trap cleanup EXIT

echo "== Go-Ye load test =="
echo "profile : $PROFILE"
echo "target  : $BASE_URL"
echo "log     : $OUT"
echo

if [ -z "$EXTERNAL_TARGET" ]; then
  echo "-- checking the database has rows before measuring it"
  # A zero here is the most common way a load test lies: everything is fast because
  # nothing is there. The threshold is deliberately low (the scale seed is the real
  # one); it exists to catch a freshly-migrated, unseeded database.
  ROWS="$(psql "$ADMIN_URL" -tAc 'select count(*) from converts' 2>/dev/null || echo missing)"
  case "$ROWS" in
    missing)
      echo "could not read the database. Set DATABASE_URL, or set GOYE_TARGET to" >&2
      echo "load test a deployed instance instead." >&2
      exit 1
      ;;
    *)
      echo "   converts: $ROWS"
      if [ "$ROWS" -lt 1000 ]; then
        echo "-- seeding at scale (this takes a few minutes)"
        (cd "$API_DIR" && DATABASE_ADMIN_URL="$ADMIN_URL" npm run -s db:seed:scale)
        ROWS="$(psql "$ADMIN_URL" -tAc 'select count(*) from converts')"
        echo "   converts after seeding: $ROWS"
      fi
      ;;
  esac

  echo "-- starting the API"
  (cd "$API_DIR" && DATABASE_URL="$DB_URL" JWT_SECRET="$JWT" \
    PORT=3000 nohup npm run -s start >/tmp/goye-api-load.log 2>&1) &
  API_PID=$!

  # Wait for the port, not for a fixed number of seconds: a fixed sleep is either
  # too short (flaky) or too long (slow), and both hide the same thing.
  for _ in $(seq 1 120); do
    if curl -fsS "$BASE_URL/health" >/dev/null 2>&1; then break; fi
    sleep 1
  done
  if ! curl -fsS "$BASE_URL/health" >/dev/null 2>&1; then
    echo "the API did not become healthy in 120 s; its log:" >&2
    tail -30 /tmp/goye-api-load.log >&2 || true
    exit 1
  fi
  echo "   healthy"
fi

echo "-- running the $PROFILE-user profile"
set +e
(cd "$API_DIR" && Goye_BASE_URL="$BASE_URL" DATABASE_URL="$DB_URL" \
  DATABASE_ADMIN_URL="$ADMIN_URL" JWT_SECRET="$JWT" \
  npx tsx src/db/scripts/load-test.ts --profile="$PROFILE" "$@") 2>&1 | tee "$OUT"
STATUS="${PIPESTATUS[0]}"
set -e

echo
echo "-- context for the number (a p95 with no machine beside it is not evidence)"
echo "   host     : $(uname -srm)"
echo "   cpus     : $(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo unknown)"
echo "   mem      : $(free -h 2>/dev/null | awk '/^Mem:/{print $2}' || echo unknown)"
echo "   postgres : $(psql "$ADMIN_URL" -tAc 'select version()' 2>/dev/null | cut -d, -f1 || echo unreachable)"
echo "   node     : $(node --version)"
echo "   converts : $(psql "$ADMIN_URL" -tAc 'select count(*) from converts' 2>/dev/null || echo unknown)"
echo "   raw log  : $OUT"
echo

if [ "$STATUS" -ne 0 ]; then
  echo "RESULT: FAILED — a scenario exceeded the p95 budget or returned non-2xx."
  exit "$STATUS"
fi

echo "RESULT: the $PROFILE-user profile passed the 2 s p95 budget."
if [ "$PROFILE" != "10000" ]; then
  echo "        This is NOT the brief's 10,000-user figure. Copy this table into"
  echo "        docs/LOAD_TEST_RESULTS.md and say which profile it was."
fi
