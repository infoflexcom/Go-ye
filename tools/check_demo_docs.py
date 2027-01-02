#!/usr/bin/env python3
"""Check that every screen name and widget key a demo document uses actually exists.

The rule this enforces (docs/MASTER_SPEC.md, and the user's own correction):
"Only use screens and buttons that exist in the app; a doc that invents a screen
is a defect."

A demo document is written by hand, usually long after the code, often from a
screenshot. The failure mode is not a typo -- it is a plausible name that reads
like it should exist (`/messages` when the constant is `/admin/messages`). The
code is the only authority, so this compares the document against it.

What it checks
    app routes   a backticked `/slash/path` must be a route constant in
                 lib/router/app_router.dart, or an API path in
                 apps/api/openapi.json (a demo doc legitimately names both --
                 `GET /metrics` is not a screen and never was)
    widget keys  a backticked token that looks like a widget key must be a
                 `Key('...')` literal somewhere under lib/
    files        a backticked `...dart` reference must exist on disk

Deliberately not checked: prose, ordering, or whether the description of a
screen is accurate. A checker cannot read intent. It catches invented names,
which is the defect that makes a document harmful rather than merely stale.

Usage:
    python3 tools/check_demo_docs.py                 # docs/phase-*-demo.md
    python3 tools/check_demo_docs.py docs/x.md ...   # specific files
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / "apps" / "mobile_desktop"
ROUTER = APP / "lib" / "router" / "app_router.dart"
OPENAPI = ROOT / "apps" / "api" / "openapi.json"

# Every backticked span, so a key is never fished out of the middle of a path
# (`test/kpi-probe/` must not yield the "key" `kpi-probe`).
SPAN_RE = re.compile(r"`([^`]+)`")
ROUTE_RE = re.compile(r"^/[a-z][a-z0-9\-]*(?:/[a-z0-9\-]+)*$")
# Widget keys are declared as Key('group-name'). Groups are the ones in use;
# ANCHORED so an English phrase that happens to contain a dash is not a key.
KEY_RE = re.compile(
    r"^(?:units|converts|convert-form|convert-detail|members|dashboard|"
    r"followup|tracts|tract-form|export|drilldown|feedback|feature-requests|"
    r"kpi|update-banner|tour|help|shell|login|splash|change-password)"
    r"-[a-z0-9\-]+$"
)
DART_FILE_RE = re.compile(r"^[A-Za-z0-9_./\-]+\.dart$")


def known_routes() -> set[str]:
    router = ROUTER.read_text(encoding="utf-8")
    routes = set(re.findall(r"= '(/[^']*)';", router))
    if OPENAPI.exists():
        spec = json.loads(OPENAPI.read_text(encoding="utf-8"))
        routes |= set(spec.get("paths", {}))
    return routes


def check(doc: Path) -> list[str]:
    text = doc.read_text(encoding="utf-8")
    problems: list[str] = []
    routes = known_routes()
    src = "\n".join(p.read_text(encoding="utf-8") for p in APP.rglob("*.dart"))
    spans = set(SPAN_RE.findall(text))

    for span in sorted(spans):
        if ROUTE_RE.match(span):
            if span not in routes:
                problems.append(
                    f"route {span} is neither an app route in app_router.dart "
                    f"nor an API path in openapi.json"
                )
        elif KEY_RE.match(span):
            if f"'{span}'" not in src:
                problems.append(f"key `{span}` is not a Key('...') anywhere under lib/")
        elif DART_FILE_RE.match(span):
            candidates = [APP / span, ROOT / span, APP / "lib" / span, APP / "test" / span]
            if not any(c.exists() for c in candidates):
                problems.append(f"file `{span}` does not exist")
    return problems


def main(argv: list[str]) -> int:
    docs = [Path(a) for a in argv[1:]] or sorted(ROOT.glob("docs/phase-*-demo.md"))
    if not docs:
        print("no demo documents found")
        return 1

    total = 0
    for doc in docs:
        problems = check(doc)
        try:
            shown = doc.resolve().relative_to(ROOT)
        except ValueError:
            shown = doc  # a scratch file outside the repo, common in the own tests
        print(f"[{'OK' if not problems else str(len(problems)) + ' problem(s)'}] {shown}")
        for p in problems:
            print(f"    - {p}")
        total += len(problems)

    if total:
        print(f"\n{total} invented reference(s). A doc naming a screen the app does")
        print("not have is a defect: fix the doc or the app, not this checker.")
        return 1
    print(f"\n{len(docs)} document(s) reference only routes, keys and files that exist")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
