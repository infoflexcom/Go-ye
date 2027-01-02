#!/usr/bin/env python3
"""Run the Phase 8.1 KPI statements against a real PostgreSQL and check them.

The statements are **extracted from `kpis.service.ts`** rather than copied here, so
there is exactly one copy of each and this cannot drift from what ships. The fixture
in `seed.sql` has numbers chosen so a wrong aggregate is visible.

Usage (from `apps/api`):
    DATABASE_URL=postgresql://... python3 test/kpi-probe/run.py

Why it exists: the sandbox that wrote this phase has PostgreSQL 16.2 without the
`ltree` extension, so `schema.sql` stands in `text` + a `<@` operator for it. That
is the only difference from production; everything else is the real database.
"""

from __future__ import annotations

import os
import pathlib
import re
import subprocess
import sys

HERE = pathlib.Path(__file__).resolve().parent
API = HERE.parent.parent
SERVICE = API / "src" / "kpis" / "kpis.service.ts"

# Every figure below is derived by hand from seed.sql, and the derivation is in
# the comment beside the rows that produce it. Where the first draft was wrong,
# the working is shown — that is the point of the exercise.
EXPECTED_Q1 = {
    # In the SELECT's order. `run.py` reads the column names out of the statement
    # and pairs them with these values positionally, so a new column in the SQL
    # fails this probe rather than silently shifting every figure after it.
    "tractsShared": 3,
    "tractsOpened": 3,
    "decisions": 13,
    "contactedWithin24hPct": 38,
    "followupCompletionPct": 75,
    "baptisedWithin6MonthsPct": 15,
    "plantedWithin6MonthsPct": 8,
    # Neglected = decided more than 7 days ago, with no follow-up log and no
    # completed task. By the time this probe runs (the fixture dates are in
    # 2026, months past): Nigeria converts 6, 8, 9, 10 and the May convert
    # (11), plus all three Ghana converts — 8 in all. Convert 7 escapes only
    # because its pray task is marked done.
    "neglectedConverts": 8,
    "activeSoulWinners": 1,
    "parishesOnboarded": 2,
    "parishesTotal": 2,
    "totalConverts": 16,
    "totalMembers": 18,
}

# The one target the brief names: 3 done of 4 due is 75%, so met.
EXPECTED_COUNTRIES = {"Nigeria": 10, "Ghana": 3}
EXPECTED_REGIONS = {"Lagos Region": 10, "Accra Region": 3}

# The same quarter scoped to Lagos Region ($4): every Nigeria row, no Ghana row.
# Contacted is 5 of 10 (not 5 of 13), baptised 2 of 10, planted 1 of 10.
# Neglected drops the three Ghana converts from the global 8, leaving the
# five Nigeria converts named above (the May convert included: the neglected
# figure is not bounded by the period).
EXPECTED_LAGOS_Q1 = {
    "tractsShared": 2,
    "tractsOpened": 3,
    "decisions": 10,
    "contactedWithin24hPct": 50,
    "followupCompletionPct": 75,
    "baptisedWithin6MonthsPct": 20,
    "plantedWithin6MonthsPct": 10,
    "neglectedConverts": 5,
    "activeSoulWinners": 1,
    "parishesOnboarded": 1,
    "parishesTotal": 1,
    "totalConverts": 10,
    "totalMembers": 12,
}
LAGOS_REGION_ID = "a0000000-0000-4000-8000-000000000002"


def extract(name: str) -> str:
    source = SERVICE.read_text(encoding="utf-8")
    match = re.search(name + r"\s*=\s*`([^`]+)`", source)
    if not match:
        raise SystemExit(f"could not find {name} in {SERVICE}")
    return match.group(1)


def column_names(sql: str) -> list[str]:
    """The `AS "name"` aliases of a SELECT, in order — the statement defines them."""
    return re.findall(r'AS "(\w+)"', sql)


def run_sql(url: str, sql: str, params: list[str]) -> str:
    """Run one statement with positional parameters, returning unaligned output."""
    for index, value in enumerate(params, start=1):
        # An empty parameter means "no country": that must become a typed NULL,
        # because `''::uuid` is an invalid uuid, not an absent one.
        literal = "NULL" if value == "" else "'" + value.replace("'", "''") + "'"
        sql = sql.replace(f"${index}", literal)
    # `-A -t` gives tab-separated rows with no decoration, which is what we parse.
    # The probe schema is not `public`, so it goes on the session's search_path:
    # production statements are written unqualified and must stay that way.
    proc = subprocess.run(
        [
            "psql",
            url,
            "-v",
            "ON_ERROR_STOP=1",
            "-A",
            "-t",
            "-F",
            "\t",  # real tab character: psql does not interpret \t here
            "-c",
            "SET search_path TO kpi_probe ; " + sql,
        ],
        capture_output=True,
        text=True,
    )
    if proc.returncode != 0:
        print(proc.stderr, file=sys.stderr)
        raise SystemExit("statement failed")
    # `SET` is run in the same -c so the schema is on the path; its tag (`SET`)
    # comes back in the output and is not data.
    lines = [
        ln
        for ln in proc.stdout.splitlines()
        if ln.strip() and ln.strip() not in {"SET", "BEGIN", "COMMIT"}
    ]
    return "\n".join(lines).strip()


def main() -> int:
    url = os.environ.get("DATABASE_URL")
    if not url:
        print("DB-SKIP: DATABASE_URL is not set (run the probe with a database)")
        return 77

    for script in ("schema.sql", "seed.sql"):
        proc = subprocess.run(
            ["psql", url, "-v", "ON_ERROR_STOP=1", "-q", "-f", str(HERE / script)],
            capture_output=True,
            text=True,
        )
        if proc.returncode != 0:
            print(f"{script} failed:\n{proc.stderr}", file=sys.stderr)
            return 1

    # $3 is the Admin country pin (empty = all countries); $4 is a non-Admin
    # caller's own-unit pin. Exactly one of them is set for a given scope.
    period = ["2026-01-01", "2026-03-31", "", ""]

    print("global totals, 2026 Q1:")
    out = run_sql(url, extract("REPORT_SQL"), period)
    # One row, columns in the order the SELECT lists them.
    values = out.splitlines()[0].split("\t") if out else []
    keys = column_names(extract("REPORT_SQL"))
    if set(keys) != set(EXPECTED_Q1):
        print(f"  FAIL the statement's columns changed: {sorted(set(keys) ^ set(EXPECTED_Q1))}")
        return 1
    problems = 0
    for key, value in zip(keys, values):
        want = EXPECTED_Q1[key]
        got = int(value)
        status = "ok  " if got == want else "FAIL"
        if got != want:
            problems += 1
        print(f"  {status} {key:28} got {got:>4}  want {want:>4}")

    print("\ndecisions by country:")
    out = run_sql(url, extract("BY_COUNTRY_SQL"), period)
    for line in out.split("\n"):
        if not line.strip():
            continue
        cells = line.split("\t")
        name, decisions = cells[1], int(cells[4])
        want = EXPECTED_COUNTRIES.get(name)
        status = "ok  " if want == decisions else "FAIL"
        if want != decisions:
            problems += 1
        print(f"  {status} {name:28} got {decisions:>4}  want {str(want):>4}")

    print("\ndecisions by region:")
    out = run_sql(url, extract("BY_REGION_SQL"), period)
    for line in out.split("\n"):
        if not line.strip():
            continue
        cells = line.split("\t")
        # id, region name, country id, country name, decisions, …
        name, country, decisions = cells[1], cells[3], int(cells[4])
        want = EXPECTED_REGIONS.get(name)
        status = "ok  " if want == decisions else "FAIL"
        if want != decisions:
            problems += 1
        print(f"  {status} {country + ' / ' + name:28} got {decisions:>4}  want {str(want):>4}")

    # The quarter must exclude May's convert; the year must include it.
    print("\nthe period is real (2026 full year includes the May convert):")
    out = run_sql(url, extract("REPORT_SQL"), ["2026-01-01", "2026-12-31", "", ""])
    decisions = int(out.splitlines()[0].split("\t")[2])
    if decisions != 14:
        problems += 1
        print(f"  FAIL decisions got {decisions} want 14")
    else:
        print(f"  ok   decisions got {decisions} want 14")

    # A non-Admin's report: pinned to their own unit ($4), never global.
    print("\nscoped to Lagos Region, 2026 Q1 (own unit and below):")
    out = run_sql(url, extract("REPORT_SQL"), ["2026-01-01", "2026-03-31", "", LAGOS_REGION_ID])
    values = out.splitlines()[0].split("\t") if out else []
    scoped = dict(zip(keys, [int(v) for v in values]))
    for key, want in EXPECTED_LAGOS_Q1.items():
        got = scoped.get(key)
        status = "ok  " if got == want else "FAIL"
        if got != want:
            problems += 1
        print(f"  {status} {key:28} got {got!s:>4}  want {want:>4}")

    out = run_sql(url, extract("BY_COUNTRY_SQL"), ["2026-01-01", "2026-03-31", "", LAGOS_REGION_ID])
    if out.strip():
        problems += 1
        print(f"  FAIL a below-country unit report must list no countries, got: {out!r}")
    else:
        print("  ok   no country rows leak into a below-country unit report")

    print()
    if problems:
        print(f"{problems} KPI figure(s) wrong")
        return 1
    print("KPI statements: every figure matches the fixture")
    return 0


if __name__ == "__main__":
    sys.exit(main())
