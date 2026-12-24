#!/usr/bin/env python3
"""Check the store listing copy against the stores' actual limits.

Phase 6.3/6.4 wrote the Play and App Store copy into `docs/store/*/README.md`, with
the character counts stated in the prose ("74 / 80"). Those counts are a promise the
stores will check, and I got three of them wrong by one or more on the first pass —
which is exactly the kind of error that is embarrassing to discover in the submission
form and trivial to catch here.

This reads the fenced block under each heading, counts what the store counts, and
compares against the documented limit. It also checks the count in the heading, so
the prose cannot drift from the text.

Exit 0 = every field within its limit and its stated count; 1 = a problem.
"""
from __future__ import annotations

import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent

#: (file, heading, limit, how the store counts it)
#: Play and Apple both count the short/promo fields as one line; descriptions count
#: characters including newlines.
FIELDS = [
    ("docs/store/android/README.md", "## App name", 30, "line"),
    ("docs/store/android/README.md", "## Short description", 80, "line"),
    ("docs/store/android/README.md", "## Full description", 4000, "raw"),
    ("docs/store/ios/README.md", "## App name and subtitle", 30, "first-line"),
    ("docs/store/ios/README.md", "## Promotional text", 170, "line"),
    ("docs/store/ios/README.md", "## Description", 4000, "raw"),
    ("docs/store/ios/README.md", "## Keywords", 100, "line"),
]

problems: list[str] = []


def fenced_after(text: str, heading: str) -> str | None:
    """The first fenced code block after [heading]."""
    try:
        start = text.index(heading)
    except ValueError:
        return None
    m = re.search(r"```[a-z]*\n(.*?)```", text[start:], re.S)
    return m.group(1).rstrip("\n") if m else None


def counted(block: str, how: str) -> int:
    if how == "raw":
        return len(block)
    if how == "first-line":
        # The App Store's "name" field is the first line; the subtitle is separate.
        return len(block.splitlines()[0].strip())
    # `line`: the store treats the field as one string. A deliberate newline would
    # be a bug, so it is collapsed rather than silently counted as zero.
    return len(" ".join(line.strip() for line in block.splitlines() if line.strip()))


def stated_count(text: str, heading: str) -> int | None:
    """The `(74 / 80)` in a heading, if the heading carries one."""
    line = text.split(heading, 1)[1].split("\n", 1)[0]
    m = re.search(r"\((\d+)\s*/\s*(\d+)\)", line)
    return int(m.group(1)) if m else None


def main() -> int:
    for rel, heading, limit, how in FIELDS:
        path = ROOT / rel
        if not path.exists():
            problems.append(f"{rel}: missing")
            continue
        text = path.read_text(encoding="utf-8")
        block = fenced_after(text, heading)
        if block is None:
            problems.append(f"{rel}: no fenced copy block under '{heading}'")
            continue

        n = counted(block, how)
        if n > limit:
            problems.append(
                f"{rel} [{heading}]: {n} characters, limit {limit} — the store "
                f"will truncate or reject it"
            )
        if n == 0:
            problems.append(f"{rel} [{heading}]: the block is empty")

        stated = stated_count(text, heading)
        if stated is not None and stated != n:
            problems.append(
                f"{rel} [{heading}]: the heading says {stated}, the text is {n}"
            )

        print(f"  {how:10s} {n:5d}/{limit}  {rel.replace('docs/store/', '')} — {heading[3:]}")

    # The summary table at the top of each pack must agree with the fields below it.
    for rel, heading in (
        ("docs/store/android/README.md", "## Short description"),
        ("docs/store/ios/README.md", "## Promotional text"),
    ):
        text = (ROOT / rel).read_text(encoding="utf-8")
        block = fenced_after(text, heading)
        n = counted(block, "line") if block else 0
        # the table row is `| Short description | 80 | 75 |`
        label = "Short description" if "android" in rel else "Promotional text"
        m = re.search(rf"\| {label} \| \d+ \| (\d+) \|", text)
        if m and int(m.group(1)) != n:
            problems.append(
                f"{rel}: the summary table says {m.group(1)} for {label}, "
                f"the text is {n}"
            )

    if problems:
        print(f"\n{len(problems)} problem(s):")
        for p in problems:
            print("  -", p)
        return 1
    print("\nstore copy: every field within its limit, every stated count right")
    return 0


if __name__ == "__main__":
    sys.exit(main())
