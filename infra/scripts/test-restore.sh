#!/usr/bin/env bash
#
# Proves that a backup of the Go-Ye database can be restored into a working
# database — and that the restored copy is not merely present but *correct*.
#
# "We have automated backups" is a belief until something reads one. The specific
# thing this checks, and why each check exists:
#
#   1. the dump restores into an empty database at all;
#   2. row counts match the source for every table that holds church records;
#   3. the ltree paths survived (hierarchy is the access rule — a restore that
#      loses paths restores a database where every leader sees nothing);
#   4. a RESTORED RLS policy still filters: the API role sees 0 rows where the
#      owner sees all. A dump that restores data but not policies is the worst
#      outcome, because the app looks correct and is wide open;
#   5. the migrations table matches, so a restore is not silently ahead/behind.
#
# Usage:
#   DATABASE_URL=postgresql://user:pass@host:5432/goye \
#   RESTORE_URL=postgresql://user:pass@host:5432/goye_restore_test \
#     bash infra/scripts/test-restore.sh
#
# For RDS the equivalent real-world drill is: restore a snapshot to a new
# instance (aws rds restore-db-instance-from-db-snapshot), then point RESTORE_URL
# at it. docs/DEPLOY_RUNBOOK.md §5 has the exact command and the monthly cadence.
#
# Exit codes: 0 the restore is proven good, 1 it is not, 77 the tools are missing
# (so CI can report "not run" rather than a false green).

set -Eeuo pipefail

DATABASE_URL="${DATABASE_URL:-}"
RESTORE_URL="${RESTORE_URL:-}"
DUMP_FILE="${DUMP_FILE:-/tmp/goye-restore-test.dump}"

fail() {
  printf '\nFAIL: %s\n' "$1" >&2
  exit 1
}

pass() {
  printf '  ok   %s\n' "$1"
}

if ! command -v pg_dump >/dev/null 2>&1 || ! command -v pg_restore >/dev/null 2>&1; then
  printf 'SKIP: pg_dump/pg_restore not installed — this check cannot run here.\n'
  exit 77
fi

[ -n "$DATABASE_URL" ] || fail "DATABASE_URL is not set"
[ -n "$RESTORE_URL" ] || fail "RESTORE_URL is not set (an empty database the dump can be restored into)"

printf 'restore test\n'
printf '  source:  %s\n' "$(printf '%s' "$DATABASE_URL" | sed -E 's#://[^@]+@#://***@#')"
printf '  target:  %s\n' "$(printf '%s' "$RESTORE_URL" | sed -E 's#://[^@]+@#://***@#')"

# ------------------------------------------------------------------ 1. dump
printf '\n1. dumping\n'
# --no-owner: the restore instance may be a different role. Ownership is not the
# property being tested; RLS policies and data are.
pg_dump --format=custom --no-owner --no-acl --file="$DUMP_FILE" "$DATABASE_URL" \
  || fail "pg_dump failed"
[ -s "$DUMP_FILE" ] || fail "the dump is empty"
pass "$(du -h "$DUMP_FILE" | cut -f1) dump written"

# ------------------------------------------------------------------ 2. restore
printf '\n2. restoring into an empty database\n'
# --exit-on-error so a partial restore is a failure, not a surprise later.
pg_restore --clean --if-exists --no-owner --no-acl --exit-on-error \
  --dbname="$RESTORE_URL" "$DUMP_FILE" \
  || fail "pg_restore failed"
pass "restore completed without error"

# ------------------------------------------------------------------ 3. data
printf '\n3. comparing row counts\n'
TABLES="org_units users converts members followup_tasks followup_logs stage_history
        tracts tract_shares audit_logs unit_stats consent_events schema_migrations"

mismatches=0
for t in $TABLES; do
  src=$(psql "$DATABASE_URL" -tAc "SELECT count(*) FROM $t" 2>/dev/null || echo "missing")
  dst=$(psql "$RESTORE_URL" -tAc "SELECT count(*) FROM $t" 2>/dev/null || echo "missing")
  if [ "$src" = "$dst" ]; then
    pass "$t: $src"
  else
    printf '  FAIL %s: source %s, restored %s\n' "$t" "$src" "$dst"
    mismatches=$((mismatches + 1))
  fi
done
[ "$mismatches" -eq 0 ] || fail "$mismatches table(s) differ — the backup is not a restore of the source"

# ------------------------------------------------------------------ 4. ltree
printf '\n4. checking the hierarchy survived\n'
# A path is `<uuid, underscores>.<uuid>…` — if these are empty, the trigger that
# maintains them did not run on restore and every visibility rule is void.
BAD_PATHS=$(psql "$RESTORE_URL" -tAc \
  "SELECT count(*) FROM org_units WHERE path IS NULL OR nlevel(path) < 1" 2>/dev/null || echo "error")
[ "$BAD_PATHS" = "0" ] || fail "$BAD_PATHS org_units have a missing or empty ltree path"
pass "every org_unit has a path"

# Depth agreement: a parish is level 6 and must be nlevel 6. If a restore lost the
# parent link the depth drifts, and the access rule silently changes for everyone.
DEPTH_BAD=$(psql "$RESTORE_URL" -tAc \
  "SELECT count(*) FROM org_units
    WHERE (level = 'country'  AND nlevel(path) <> 1)
       OR (level = 'region'   AND nlevel(path) <> 2)
       OR (level = 'province' AND nlevel(path) <> 3)
       OR (level = 'zone'     AND nlevel(path) <> 4)
       OR (level = 'area'     AND nlevel(path) <> 5)
       OR (level = 'parish'   AND nlevel(path) <> 6)" 2>/dev/null || echo "error")
[ "$DEPTH_BAD" = "0" ] || fail "$DEPTH_BAD org_units sit at the wrong depth for their level"
pass "every org_unit is at the depth its level requires"

# ------------------------------------------------------------------ 5. RLS
printf '\n5. checking row-level security still filters after restore\n'
# This is the check that matters most. A dump restores rows easily; it restores
# POLICIES only if they were in the dump and the role they apply to exists.
APP_ROLE="${APP_ROLE:-goye_app}"
POLICY_COUNT=$(psql "$RESTORE_URL" -tAc \
  "SELECT count(*) FROM pg_policies WHERE schemaname = 'public'" 2>/dev/null || echo 0)
if [ "${POLICY_COUNT:-0}" -lt 5 ]; then
  fail "only $POLICY_COUNT RLS policies present after restore — the restored database is not protected"
fi
pass "$POLICY_COUNT RLS policies restored"

# pg_dump --no-acl deliberately does not carry grants, so the restored tables are
# owned by whoever ran the restore and the app role has nothing. Re-grant here —
# it is a documented step of the real runbook too, and doing it in the script
# means the drill proves the *sequence* an operator will follow, not a tidier one.
psql "$RESTORE_URL" -v ON_ERROR_STOP=1 >/dev/null 2>&1 <<SQL || true
GRANT USAGE ON SCHEMA public TO $APP_ROLE;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO $APP_ROLE;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO $APP_ROLE;
SQL

RLS_ROWS=$(psql "$RESTORE_URL" -tAc \
  "SET ROLE $APP_ROLE; SELECT count(*) FROM converts" 2>/dev/null || echo "error")
if [ "$RLS_ROWS" = "error" ]; then
  # The role itself is not in a data-only dump; that is expected and is why the
  # deploy runbook creates it before restoring. Say so rather than passing.
  printf '  note the app role %s does not exist in the restore target —\n' "$APP_ROLE"
  printf '       create it (DEPLOY_RUNBOOK §2) and re-run to prove filtering.\n'
  fail "cannot prove RLS filtering: role $APP_ROLE missing"
fi
# With no session identity set, the policy must return nothing. 0 is the pass.
[ "$RLS_ROWS" = "0" ] || fail "the app role sees $RLS_ROWS converts with no identity set — RLS is not applying"
pass "the app role sees 0 converts with no identity (RLS applies)"

printf '\nPASS: the backup restores into a correct, protected database.\n'
printf '  dump kept at %s for inspection\n' "$DUMP_FILE"
