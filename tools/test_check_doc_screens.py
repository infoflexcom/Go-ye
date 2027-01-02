#!/usr/bin/env python3
"""Mutation tests for tools/check_doc_screens.py.

The three real defects this checker exists for were caught by a human reading the
docs during the Phase 8 audit, not by a tool. This file makes sure the tool would
now catch them, and — just as important — that it does not fire on the legitimate
OS paths and on the corrected lines that talk *about* the missing screen.

Run from the repository root:
    python3 tools/test_check_doc_screens.py
"""
from __future__ import annotations

import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
CHECKER = ROOT / "tools" / "check_doc_screens.py"

CASES = [
    # The three defects exactly as they were written, verbatim from the audit.
    (
        "COMPLIANCE 5.1 as it was",
        "| 5.1 | Privacy policy published and reachable in the app | "
        "`docs/PRIVACY_POLICY.md`; in-app Settings \u2192 Privacy | \u2705 |\n",
        "Settings -> Privacy",
    ),
    (
        "PRIVACY_POLICY header as it was",
        "This page is the wording the app shows in **Settings \u2192 Privacy** and the "
        "exact text a person is asked to agree to.\n",
        "Settings -> Privacy",
    ),
    (
        "HELPDESK as it was",
        "the app version from Settings \u2192 About, what was tapped, what was expected\n",
        "Settings -> About",
    ),
    # Must NOT fire: operating-system and GitHub settings are real.
    (
        "Windows Settings -> Apps is legitimate",
        "uninstall **Go-Ye** from *Settings \u2192 Apps*, then reinstall\n",
        None,
    ),
    (
        "GitHub Settings -> Secrets is legitimate",
        # The real CREDENTIALS_NEEDED.md line, with the context that identifies it
        # as GitHub rather than the app.
        "Add the repository secret (in GitHub, under "
        "*Settings \u2192 Secrets and variables \u2192 Actions*) or AWS **SSM Parameter Store**.\n",
        None,
    ),
    (
        "Windows Settings -> About is legitimate",
        "check the Windows version in Settings \u2192 About\n",
        None,
    ),
    # Must NOT fire: the corrected lines say the screen does not exist.
    (
        "a correction naming the missing screen",
        "This page is **not** shown in a \"Settings \u2192 Privacy\" screen. "
        "There is no Settings screen in the app.\n",
        None,
    ),
    (
        "the helpdesk correction",
        "there is no Settings \u2192 About screen) \u2014 what was tapped\n",
        None,
    ),
    (
        "a document with no settings path at all",
        "Open `/converts` and press `converts-add`.\n",
        None,
    ),
]


def run(text: str) -> tuple[int, str]:
    with tempfile.NamedTemporaryFile("w", suffix=".md", delete=False) as f:
        f.write(text)
        path = f.name
    r = subprocess.run([sys.executable, str(CHECKER), path], capture_output=True, text=True)
    pathlib.Path(path).unlink()
    return r.returncode, r.stdout + r.stderr


def main() -> int:
    caught = passed = failed = 0
    for name, text, expect in CASES:
        code, out = run(text)
        if expect is None:
            if code == 0:
                passed += 1
            else:
                failed += 1
                print(f"FAIL {name}: false positive\n{out}")
        else:
            if code != 0 and expect in out:
                caught += 1
            elif code != 0:
                failed += 1
                print(f"FAIL {name}: rejected for the wrong reason (wanted {expect!r})\n{out}")
            else:
                failed += 1
                print(f"FAIL {name}: NOT CAUGHT -- a doc could point at a ghost screen\n{out}")

    print(f"check_doc_screens tests: {caught} defects caught, {passed} legitimate passes, "
          f"{failed} failed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
