#!/usr/bin/env python3
"""Check that a document naming the app's Settings screen is telling the truth.

The Phase 8 audit found: **the app has no Settings screen.** It has never had one.
Three documents said otherwise, in the ordinary prose that a route checker cannot
see:

    COMPLIANCE.md      "in-app Settings -> Privacy"                     (row 5.1)
    PRIVACY_POLICY.md  "the wording the app shows in Settings -> Privacy" (header)
    HELPDESK.md        "the app version from Settings -> About"          (reaching
                                                                         engineering)

The third is the worst of them: it told helpdesk staff to look in a place that does
not exist, in the one document whose job is to be followed under pressure.

Why this checker is one rule and not a general prose parser
    Two earlier versions of this script tried to infer screen names from prose and
    from any `A -> B` chain. They produced 104 and then 34 findings, with a hit rate
    near zero: `->` is used throughout this repository for data flow
    (`NestJS -> Postgres`), for the convert stage ladder
    (`New Convert -> Believers' Class`), and for external consoles
    (`Play Console -> Android vitals`). A checker that cries wolf on real technical
    writing is worse than no checker, because it teaches people to skip it.

    So this checks exactly one thing, precisely: **`Settings -> X`, where X is not
    one of the operating systems' own settings pages.** It is narrow on purpose.
    When a Settings screen is eventually built, this list becomes the record of what
    the docs must then be updated to.

If the app ever gains a real Settings screen, add its name here OR delete this
checker and the three documents' corrections are still in place. Either is honest;
silently widening the allowlist to make a red run green is not.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# Settings pages that belong to an OPERATING SYSTEM or another product, not to the
# app. Naming these is legitimate -- but only on a line that says which system it
# is, because "Settings -> About" with no context is almost always the ghost app
# screen. Hence OS_TERMS below: the allowlist only applies with a corroborating word.
OS_SETTINGS = {
    "apps",
    "secrets and variables",
    "secrets",
    "variables",
    "actions",
    "privacy",
    "about",
    "update",
    "windows update",
    "display",
    "network",
    "bluetooth",
}

# A line naming an OS settings page must say which OS or product it means.
OS_TERMS = re.compile(
    r"\b(Windows|Android|iOS|iPhone|macOS|GitHub|AWS|Play Store|Play Console|"
    r"Chrome|Firefox|Edge|Safari|settings app|registry|installer|uninstall)\b",
    re.IGNORECASE,
)
# Context is read from the paragraph, not just the line: a table row lives on one
# line and its header or preceding sentence carries the product name. Reading a
# window around the match is how a human reads the sentence.
CONTEXT_LINES = 4

# A line that explicitly says the app has no such screen is correcting the record,
# not inventing one. Both of ours are written this way.
CORRECTIONS = re.compile(
    r"\b(no Settings|not shown in|does not exist|there is no)\b", re.IGNORECASE
)

SETTINGS_PATH = re.compile(r"Settings\s*(?:->|→)\s*([A-Za-z][A-Za-z ]{0,30})")


def check(doc: Path) -> list[str]:
    problems: list[str] = []
    lines = doc.read_text(encoding="utf-8").splitlines()
    for n, line in enumerate(lines, 1):
        # The paragraph this line sits in, for deciding whether an OS Settings is meant.
        near = "\n".join(lines[max(0, n - 1 - CONTEXT_LINES) : n + CONTEXT_LINES])
        for m in SETTINGS_PATH.finditer(line):
            target = m.group(1).strip().lower().rstrip(".")
            if CORRECTIONS.search(line) or CORRECTIONS.search(near):
                # This paragraph says the screen does not exist -- it is the
                # correction, not the defect. Matched across the paragraph because
                # a correction sentence wraps.
                continue
            if any(target.startswith(os) for os in OS_SETTINGS) and OS_TERMS.search(near):
                # An OS or GitHub settings page, named with the product it belongs
                # to. Legitimate: "uninstall from Settings -> Apps" on Windows.
                continue
            problems.append(
                f"line {n}: `Settings -> {m.group(1).strip()}` — the app has no "
                f"Settings screen, so this cannot be followed"
            )
    return problems


def main(argv: list[str]) -> int:
    docs = [Path(a) for a in argv[1:]] or sorted((ROOT / "docs").rglob("*.md"))
    total = 0
    for doc in docs:
        problems = check(doc)
        if not problems:
            continue
        try:
            shown = doc.resolve().relative_to(ROOT)
        except ValueError:
            shown = doc
        print(f"[{len(problems)} problem(s)] {shown}")
        for p in problems:
            print(f"    - {p}")
        total += len(problems)

    if total:
        print(f"\n{total} instruction(s) pointing at a Settings screen the app does not have.")
        print("A document that names a screen which does not exist is a defect.")
        return 1
    print(f"{len(docs)} document(s): no instructions pointing at a non-existent Settings screen")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
