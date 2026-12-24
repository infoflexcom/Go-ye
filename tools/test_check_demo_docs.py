#!/usr/bin/env python3
"""Mutation tests for tools/check_demo_docs.py.

A checker that has only ever seen a clean tree is not a checker (D-58). This
plant each kind of invented reference in a scratch copy of a demo document and
asserts the checker rejects it, plus two legitimate documents that must pass.

Run from the repository root:
    python3 tools/test_check_demo_docs.py
"""
from __future__ import annotations

import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
CHECKER = ROOT / "tools" / "check_demo_docs.py"

# A minimal document that should pass: one real app route, one real API path,
# one real key, one real file.
GOOD = """# demo

Open `/converts` and press `converts-add`.

Check `GET /metrics` returns text.

See `test/converts_test.dart` and `lib/data/updater.dart`.
"""

CASES = [
    (
        "invented app route",
        GOOD + "\nThen open `/reports-old`.\n",
        "route /reports-old",
    ),
    (
        "app route that is an API path is allowed",
        GOOD + "\nAlso `/dashboards/me` is an endpoint.\n",
        None,  # must pass: it is in openapi.json
    ),
    (
        "invented widget key",
        GOOD + "\nPress `converts-archive`.\n",
        "key `converts-archive`",
    ),
    (
        "invented dart file",
        GOOD + "\nSee `lib/features/ghost/ghost_screen.dart`.\n",
        "file `lib/features/ghost/ghost_screen.dart`",
    ),
    (
        "a bare word with a dash is not a key",
        GOOD + "\nThis is a long-standing note.\n",
        None,  # must pass: not in a key group
    ),
    (
        "a key name inside a longer path is not a key",
        GOOD + "\nThe probe lives in `test/kpi-probe/`.\n",
        None,  # must pass: whole span is a path, not a key
    ),
]


def run(doc_text: str) -> tuple[int, str]:
    with tempfile.NamedTemporaryFile("w", suffix=".md", delete=False) as f:
        f.write(doc_text)
        path = f.name
    r = subprocess.run(
        [sys.executable, str(CHECKER), path],
        capture_output=True,
        text=True,
    )
    pathlib.Path(path).unlink()
    return r.returncode, r.stdout + r.stderr


def main() -> int:
    caught = passed = failed = 0
    for name, text, expect in CASES:
        code, out = run(text)
        if expect is None:
            ok = code == 0
            if ok:
                passed += 1
            else:
                failed += 1
                print(f"FAIL {name}: should have passed\n{out}")
        else:
            ok = code != 0 and expect in out
            if ok:
                caught += 1
            elif code != 0:
                failed += 1
                print(f"FAIL {name}: rejected, but not for the expected reason "
                      f"(wanted {expect!r})\n{out}")
            else:
                failed += 1
                print(f"FAIL {name}: not caught -- a doc could invent this\n{out}")

    print(f"check_demo_docs tests: {caught} mutations caught, {passed} pass, {failed} failed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
